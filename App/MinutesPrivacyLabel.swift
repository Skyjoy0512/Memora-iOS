import Foundation

/// Short names shown for a record's privacy classification on the renewal
/// screens. The stored enum raw values and full meanings stay unchanged.
enum MinutesPrivacyLabel {
  static func title(_ classification: RecordPrivacy.Classification) -> String {
    switch classification {
    case .unknown: "まだ"
    case .general: "社内"
    case .personal: "お客さま"
    case .sensitive: "秘密"
    }
  }
}
