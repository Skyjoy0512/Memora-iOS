import Foundation
import Security

/// Keeps credentials in the device's Keychain.
enum KeychainStore {
  private static let service = "app.memora.keys"
  private static let mutationLock = NSRecursiveLock()

  @discardableResult
  static func set(_ value: String?, forKey key: String) -> Bool {
    mutationLock.lock()
    defer { mutationLock.unlock() }

    let match = query(for: key)
    if let value, !value.isEmpty {
      return write(Data(value.utf8), matching: match, protection: protection(for: key))
    }
    let status = SecItemDelete(match as CFDictionary)
    return status == errSecSuccess || status == errSecItemNotFound
  }

  enum ReadOutcome {
    case absent
    case value(String)
    case unavailable
  }

  /// Keeps "not saved" separate from "could not read", so a locked Keychain
  /// never makes an encryption password look unset.
  static func readOutcome(forKey key: String) -> ReadOutcome {
    mutationLock.lock()
    defer { mutationLock.unlock() }

    // Recheck availability on every read so a device lock takes effect and a
    // temporary failure does not hide the item after unlocking.
    var match = query(for: key)
    match[kSecReturnData as String] = true
    match[kSecMatchLimit as String] = kSecMatchLimitOne
    var result: AnyObject?
    let status = SecItemCopyMatching(match as CFDictionary, &result)
    if status == errSecItemNotFound { return .absent }
    guard status == errSecSuccess, let data = result as? Data,
          let value = String(data: data, encoding: .utf8) else { return .unavailable }
    return .value(value)
  }

  static func string(forKey key: String) -> String? {
    guard case .value(let value) = readOutcome(forKey: key) else { return nil }
    return value
  }

  static func replaceIfUnchanged(_ value: String, expected: String, forKey key: String) -> Bool {
    mutationLock.lock()
    defer { mutationLock.unlock() }
    guard string(forKey: key) == expected else { return false }
    return set(value, forKey: key)
  }

  static func has(_ key: String) -> Bool {
    string(forKey: key) != nil
  }

  /// The sign-ins a summary or another AI request sends with. They have to stay
  /// readable after the phone is locked, or a request that was started in the
  /// hand fails in the pocket. Everything else needs an unlocked phone.
  static func isNeededWhileLocked(_ key: String) -> Bool {
    key.hasPrefix("ai.") || key == "bridge.device.token"
      || key == "chatgpt.plan.ready" || key == "chatgpt.connection" || key == "chatgpt.clientID"
      || key == "chatgpt.hostIdentity"
  }

  private static func protection(for key: String) -> CFString {
    isNeededWhileLocked(key) ? kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
      : kSecAttrAccessibleWhenUnlockedThisDeviceOnly
  }

  /// Items saved by an earlier version keep their old protection until they are
  /// written again. Run once per launch while the phone is unlocked.
  static func updateProtection() {
    mutationLock.lock()
    defer { mutationLock.unlock() }
    let all: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecReturnAttributes as String: true,
      kSecMatchLimit as String: kSecMatchLimitAll
    ]
    var result: AnyObject?
    guard SecItemCopyMatching(all as CFDictionary, &result) == errSecSuccess,
          let items = result as? [[String: Any]] else { return }
    for item in items {
      guard let key = item[kSecAttrAccount as String] as? String, isNeededWhileLocked(key),
            item[kSecAttrAccessible as String] as? String != kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String
      else { continue }
      _ = SecItemUpdate(query(for: key) as CFDictionary,
        [kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly] as CFDictionary)
    }
  }

  static func write(
    _ data: Data,
    matching query: [String: Any],
    protection: CFString = kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
    update: (CFDictionary, CFDictionary) -> OSStatus = SecItemUpdate,
    add: (CFDictionary) -> OSStatus = { SecItemAdd($0, nil) }
  ) -> Bool {
    let attributes: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: protection
    ]
    // Commit protection and data together, leaving the old value intact on
    // failure. An add is needed only for an item that does not exist yet.
    let status = update(query as CFDictionary, attributes as CFDictionary)
    if status == errSecSuccess { return true }
    guard status == errSecItemNotFound else { return false }
    let addStatus = add(query.merging(attributes) { _, new in new } as CFDictionary)
    if addStatus == errSecDuplicateItem {
      return update(query as CFDictionary, attributes as CFDictionary) == errSecSuccess
    }
    return addStatus == errSecSuccess
  }

  private static func query(for key: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: key
    ]
  }
}
