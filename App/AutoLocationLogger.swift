import CoreLocation
import Foundation
import UIKit

/// Retired automatic location logger. Existing stored journal entries and inbox
/// records remain readable and backed up; new background location collection
/// and the always-location authorization request are disabled.
///
/// On the main actor: the manager is created on the main thread, so its delegate
/// callbacks arrive there, and the state it keeps is only touched from one place.
@MainActor
final class AutoLocationLogger: NSObject, CLLocationManagerDelegate {
  static let shared = AutoLocationLogger()

  static let enabledKey = "memora.autoLifeLog.enabled"
  static let excludedPlacesKey = "memora.autoLifeLog.excludedPlaces"
  static let inboxKey = "memoraAutoLifeLogInbox"
  /// The last station recorded, so the 30-minute repeat guard survives the app
  /// being relaunched in the background for each significant change.
  private static let lastStationTitleKey = "memora.autoLifeLog.lastStationTitle"
  private static let lastStationAtKey = "memora.autoLifeLog.lastStationAt"

  /// A place events within 200 m of are not recorded.
  struct ExcludedPlace: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var latitude: Double
    var longitude: Double
  }

  /// What the debug check found, so a run that recorded nothing says why.
  enum DebugStationResult: Equatable {
    case disabled
    case denied
    case station(String)
    case noStation
    case excluded
    case failed
    case saveFailed
    case cancelled

    var message: String {
      switch self {
      case .disabled:
        "移動と滞在の自動記録は終了しています。"
      case .denied:
        "位置情報が許可されていません。"
      case .station(let name):
        "\(name)駅付近を通過 を記録しました。"
      case .noStation:
        "近くに駅が見つかりませんでした。"
      case .excluded:
        "この場所は「記録しない場所」に入っています。"
      case .failed:
        "現在地を確認できませんでした。"
      case .saveFailed:
        "自動記録を保存できませんでした。既存の記録は保持しています。"
      case .cancelled:
        "設定や位置情報の許可が変わったため、記録を中止しました。"
      }
    }
  }

  private static let stationRepeatWindow: TimeInterval = 30 * 60
  private static let minimumStay: TimeInterval = 10 * 60
  private static let exclusionRadius: CLLocationDistance = 200

  private let manager = CLLocationManager()
  private var locationGeneration = UUID()
  /// Set while the debug screen waits for one location check's outcome.
  private var debugCompletion: ((DebugStationResult) -> Void)?

  static var isEnabled: Bool {
    UserDefaults.standard.bool(forKey: enabledKey)
  }

  override init() {
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
  }

  /// Automatic background location logging is retired. Existing journal data
  /// stays readable and backed up; no new always-location permission is asked.
  func startIfEnabled() {
    stopMonitoring()
  }

  /// Retained for source compatibility with old call sites; automatic logging
  /// can no longer be enabled.
  func enable(completion: @escaping (Bool) -> Void) {
    completion(false)
  }

  func handleSceneInactive() {}
  func resolvePendingEnableOnActivation() {}
  func discardPendingEnable() {}

  func disable() {
    UserDefaults.standard.set(false, forKey: Self.enabledKey)
    stopMonitoring()
  }

  /// Runs one station check from the current location, for the debug screen, and
  /// reports what it found so a run without a station is distinguishable.
  func debugEvaluateCurrentLocation(completion: @escaping (DebugStationResult) -> Void) {
    guard Self.isEnabled else {
      completion(.disabled)
      return
    }
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      debugCompletion = completion
      manager.requestLocation()
    case .notDetermined:
      manager.requestWhenInUseAuthorization()
      completion(.denied)
    case .denied, .restricted:
      completion(.denied)
    @unknown default:
      completion(.failed)
    }
  }

  private func startMonitoring() {
    locationGeneration = UUID()
    manager.startMonitoringSignificantLocationChanges()
    manager.startMonitoringVisits()
  }

  private func stopMonitoring() {
    locationGeneration = UUID()
    manager.stopMonitoringSignificantLocationChanges()
    manager.stopMonitoringVisits()
  }

  // MARK: - Authorization

  nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    MainActor.assumeIsolated { handleAuthorizationChange(manager) }
  }

  private func handleAuthorizationChange(_ manager: CLLocationManager) {
    locationGeneration = UUID()
  }

  // MARK: - Locations

  nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    MainActor.assumeIsolated { handleLocations(locations) }
  }

  private func handleLocations(_ locations: [CLLocation]) {
    guard let location = locations.last else {
      completeDebug(with: .failed)
      return
    }
    // Significant changes are coarse; a fix poorer than a kilometre is not a
    // reliable station.
    guard location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 1_000 else {
      completeDebug(with: .failed)
      return
    }
    if debugCompletion != nil {
      runProtected {
        self.completeDebug(with: await self.recordStationPass(at: location, requiresAlwaysAuthorization: false))
      }
      return
    }
    guard Self.isEnabled else { return }
    runProtected { await self.recordStationPass(at: location) }
  }

  private func completeDebug(with result: DebugStationResult) {
    let completion = debugCompletion
    debugCompletion = nil
    completion?(result)
  }

  /// Keeps the work alive to its end when the app was launched in the background
  /// for a location event: without this, the system can suspend it before the
  /// inbox write lands.
  private func runProtected(_ operation: @escaping @MainActor () async -> Void) {
    Task { @MainActor in
      let taskID = UIApplication.shared.beginBackgroundTask(withName: "AutoLifeLog")
      await operation()
      if taskID != .invalid {
        UIApplication.shared.endBackgroundTask(taskID)
      }
    }
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    // A failed fix is not worth surfacing; the next one may succeed.
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didVisit visit: CLVisit) {
    MainActor.assumeIsolated { handleVisit(visit) }
  }

  private func handleVisit(_ visit: CLVisit) {
    guard Self.isEnabled else { return }
    let arrival = visit.arrivalDate
    let departure = visit.departureDate
    // Both ends must be known, or the stay is still in progress.
    guard arrival != .distantPast, departure != .distantFuture, departure > arrival else { return }
    guard departure.timeIntervalSince(arrival) >= Self.minimumStay else { return }

    let location = CLLocation(latitude: visit.coordinate.latitude, longitude: visit.coordinate.longitude)
    guard !Self.isExcluded(location) else { return }
    runProtected { await self.recordVisit(at: location, arrival: arrival, departure: departure) }
  }

  @discardableResult
  private func recordStationPass(at location: CLLocation, requiresAlwaysAuthorization: Bool = true) async -> DebugStationResult {
    guard Self.isEnabled else { return .disabled }
    guard isLocationAuthorized(requiresAlways: requiresAlwaysAuthorization) else { return .denied }
    let generation = locationGeneration
    guard !Self.isExcluded(location) else { return .excluded }
    let resolved = await PlaceNameResolver.nearestStation(to: location)
    guard !Task.isCancelled, locationGeneration == generation else { return .cancelled }
    guard Self.isEnabled else { return .disabled }
    guard isLocationAuthorized(requiresAlways: requiresAlwaysAuthorization) else { return .denied }
    guard !Self.isExcluded(location) else { return .excluded }
    guard let station = resolved,
          station.location.distance(from: location) <= 400 else { return .noStation }

    let base = PlaceNameResolver.stationNameWithoutSuffix(station.name)
    let title = "\(base)駅付近を通過"
    let now = Date.now

    // The guard is kept in UserDefaults: a significant change can relaunch the
    // app as a fresh process, where an in-memory value would be gone.
    let defaults = UserDefaults.standard
    if defaults.string(forKey: Self.lastStationTitleKey) == title,
       let stamp = defaults.object(forKey: Self.lastStationAtKey) as? Double,
       now.timeIntervalSince1970 >= stamp,
       now.timeIntervalSince1970 - stamp < Self.stationRepeatWindow {
      return .station(base)
    }
    if inboxHasRecent(title: title, within: Self.stationRepeatWindow, now: now) {
      return .station(base)
    }
    let saved = appendToInbox(
      LifeLogEntry(
        id: UUID(),
        createdAt: now,
        title: title,
        summary: "移動中に自動で記録しました。",
        source: .automatic,
        meetingID: nil,
        kind: .location,
        origin: .stationPass,
        latitude: Self.rounded(location.coordinate.latitude),
        longitude: Self.rounded(location.coordinate.longitude)
      )
    )
    guard saved else { return .saveFailed }
    defaults.set(title, forKey: Self.lastStationTitleKey)
    defaults.set(now.timeIntervalSince1970, forKey: Self.lastStationAtKey)
    return .station(base)
  }

  private func recordVisit(at location: CLLocation, arrival: Date, departure: Date) async {
    guard Self.isEnabled, isLocationAuthorized(requiresAlways: true), !Self.isExcluded(location) else { return }
    let generation = locationGeneration
    let name = await PlaceNameResolver.nearestPlaceName(to: location)
    guard !Task.isCancelled, locationGeneration == generation, Self.isEnabled,
          isLocationAuthorized(requiresAlways: true), !Self.isExcluded(location) else { return }
    let title = "\(name)に滞在"
    if inboxHasRecent(title: title, within: Self.minimumStay, now: arrival) {
      return
    }
    appendToInbox(
      LifeLogEntry(
        id: UUID(),
        createdAt: arrival,
        title: title,
        summary: "滞在を自動で記録しました。",
        source: .automatic,
        meetingID: nil,
        kind: .location,
        origin: .visit,
        endDate: departure,
        latitude: Self.rounded(location.coordinate.latitude),
        longitude: Self.rounded(location.coordinate.longitude)
      )
    )
  }

  // MARK: - Inbox

  private func isLocationAuthorized(requiresAlways: Bool) -> Bool {
    manager.authorizationStatus == .authorizedAlways
      || (!requiresAlways && manager.authorizationStatus == .authorizedWhenInUse)
  }

  /// Adds a record to the inbox the model imports. Kept local and small: no
  /// address or raw path, only the name and a rounded coordinate.
  @discardableResult
  private func appendToInbox(_ entry: LifeLogEntry) -> Bool {
    do {
      var entries: [LifeLogEntry]
      switch RecordStore.load(Self.inboxKey) {
      case .absent: entries = []
      case .failed: throw CocoaError(.fileReadUnknown)
      case .data(let data): entries = try JSONDecoder().decode([LifeLogEntry].self, from: data)
      }
      entries.append(entry)
      try RecordStore.saveNow(entries, key: Self.inboxKey)
      // The model may be alive in the foreground; let it take the record now
      // instead of waiting for the next activation.
      NotificationCenter.default.post(name: .autoLifeLogInboxDidChange, object: nil)
      return true
    } catch {
      LocalSaveFailure.report("自動記録を保存できませんでした。既存の記録は保持しています。ストレージの空き容量を確認して、もう一度お試しください。")
      return false
    }
  }

  @MainActor
  private func inboxHasRecent(title: String, within: TimeInterval, now: Date) -> Bool {
    guard case .data(let data) = RecordStore.load(Self.inboxKey),
          let entries = try? JSONDecoder().decode([LifeLogEntry].self, from: data) else {
      return false
    }
    return entries.contains {
      $0.title == title && now.timeIntervalSince($0.createdAt) < within && now.timeIntervalSince($0.createdAt) >= 0
    }
  }

  // MARK: - Excluded places

  static var excludedPlaces: [ExcludedPlace] {
    guard let data = UserDefaults.standard.data(forKey: excludedPlacesKey),
          let list = try? JSONDecoder().decode([ExcludedPlace].self, from: data) else {
      return []
    }
    return list
  }

  static func addExcludedPlace(name: String, latitude: Double, longitude: Double) {
    var list = excludedPlaces
    list.append(ExcludedPlace(id: UUID(), name: name, latitude: latitude, longitude: longitude))
    if let data = try? JSONEncoder().encode(list) {
      UserDefaults.standard.set(data, forKey: excludedPlacesKey)
    }
  }

  static func removeExcludedPlace(_ id: UUID) {
    let list = excludedPlaces.filter { $0.id != id }
    if let data = try? JSONEncoder().encode(list) {
      UserDefaults.standard.set(data, forKey: excludedPlacesKey)
    }
  }

  static func isExcluded(_ location: CLLocation) -> Bool {
    excludedPlaces.contains { place in
      CLLocation(latitude: place.latitude, longitude: place.longitude)
        .distance(from: location) <= exclusionRadius
    }
  }

  /// Three decimals is about 100 m, enough to name a place without pinning an
  /// address.
  static func rounded(_ value: Double) -> Double {
    (value * 1_000).rounded() / 1_000
  }
}

extension Notification.Name {
  /// Posted when the automatic logger adds a record to its inbox, so a running
  /// model can import it without waiting for the app to be reactivated.
  static let autoLifeLogInboxDidChange = Notification.Name("memoraAutoLifeLogInboxDidChange")
}
