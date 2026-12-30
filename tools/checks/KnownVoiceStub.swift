import Foundation

// The voice store is iPhone-only (Keychain, file protection); these checks only
// need the hook that forgets a voice together with its person.
extension MemoraModel {
  @discardableResult
  func forgetVoice(of personID: UUID) -> Bool { true }
}
