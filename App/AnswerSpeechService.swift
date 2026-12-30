import AVFAudio
import Foundation
import Observation

/// Reads a finished answer aloud with the system voice, the way the read-aloud
/// action does in the source app. It shares the audio session through
/// `AudioSessionCoordinator`, so it never sounds on top of a recording and a
/// recording can silence it before taking the session.
@MainActor
@Observable
final class AnswerSpeechService {
  /// The answer being read, or nil.
  private(set) var speakingMessageID: UUID?
  /// Shown when the voice could not start.
  private(set) var errorMessage: String?
  /// Spoken phrases of the active answer and the one being read now.
  private(set) var phrases: [String] = []
  private(set) var phraseIndex = 0

  @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
  @ObservationIgnored private let finishDelegate = SpeechFinishDelegate()
  @ObservationIgnored private var startPhrase = 0
  @ObservationIgnored private var phraseUTF16Starts: [Int] = []
  /// The session claim this reading holds, so only this reading gives it up.
  @ObservationIgnored private var sessionToken: AudioSessionCoordinator.Token?
  /// The coordinator's handle for silencing this reading when another player
  /// takes over.
  @ObservationIgnored private var playbackPauserID: UUID?

  init() {
    finishDelegate.onFinish = { [weak self] in
      Task { @MainActor in self?.stop() }
    }
    finishDelegate.onRange = { [weak self] range in
      Task { @MainActor in self?.mark(range) }
    }
    synthesizer.delegate = finishDelegate
    // Registered once, so a recording can silence a reading before it takes the
    // session. The handler holds this service weakly.
    AudioSessionCoordinator.shared.registerStopper(.playback) { [weak self] in
      self?.stop()
    }
  }

  /// Reads this answer, or stops if it is the one already playing.
  func toggle(messageID: UUID, text: String) {
    if speakingMessageID == messageID {
      stop()
    } else {
      speak(messageID: messageID, text: text, from: 0)
    }
  }

  /// Starts reading at one phrase, or stops when that is already the answer.
  func speak(messageID: UUID, text: String, from phrase: Int) {
    let chunks = Self.phrases(from: text)
    guard !chunks.isEmpty else { return }
    let start = min(max(phrase, 0), chunks.count - 1)
    stop()
    guard let token = AudioSessionCoordinator.shared.claim(.playback) else {
      errorMessage = AudioSessionCoordinator.shared.refusal(for: .playback)
        ?? "今は読み上げできません。"
      return
    }
    sessionToken = token
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .spokenAudio)
      try session.setActive(true)
    } catch {
      AudioSessionCoordinator.shared.release(token)
      sessionToken = nil
      errorMessage = "読み上げを開始できませんでした。"
      return
    }
    phrases = chunks
    phraseIndex = start
    startPhrase = start
    var starts: [Int] = []
    var offset = 0
    for index in start..<chunks.count {
      starts.append(offset)
      offset += (chunks[index] as NSString).length
    }
    phraseUTF16Starts = starts
    speakingMessageID = messageID
    if playbackPauserID == nil {
      playbackPauserID = AudioSessionCoordinator.shared.registerPlaybackPauser { [weak self] in
        self?.stop()
      }
    }
    let utterance = AVSpeechUtterance(string: chunks[start...].joined())
    utterance.voice = AVSpeechSynthesisVoice(language: "ja-JP")
    utterance.rate = AVSpeechUtteranceDefaultSpeechRate
    synthesizer.speak(utterance)
  }

  static func phrases(from text: String) -> [String] {
    var result: [String] = []
    var current = ""
    for character in text {
      current.append(character)
      if character == "。" || character == "！" || character == "？" || character == "\n" || current.count >= 16 {
        if !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { result.append(current) }
        current = ""
      }
    }
    if !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { result.append(current) }
    return result
  }

  private func mark(_ range: NSRange) {
    guard range.location >= 0, !phraseUTF16Starts.isEmpty else { return }
    var local = 0
    for (index, start) in phraseUTF16Starts.enumerated() where start <= range.location {
      local = index
    }
    let next = startPhrase + local
    if next != phraseIndex { phraseIndex = next }
  }

  func stop() {
    if synthesizer.isSpeaking {
      synthesizer.stopSpeaking(at: .immediate)
    }
    speakingMessageID = nil
    phrases = []
    phraseIndex = 0
    phraseUTF16Starts = []
    startPhrase = 0
    if let playbackPauserID {
      AudioSessionCoordinator.shared.unregisterPlaybackPauser(playbackPauserID)
      self.playbackPauserID = nil
    }
    // Gives the session back only for this reading's own claim, so stopping it
    // cannot silence a recording or a newer playback.
    if let sessionToken {
      AudioSessionCoordinator.shared.release(sessionToken)
      self.sessionToken = nil
    }
  }

  func clearError() {
    errorMessage = nil
  }
}

/// Reports when the system voice finishes or is interrupted, so the service can
/// give the session back. It only forwards; the service decides what to do.
private final class SpeechFinishDelegate: NSObject, AVSpeechSynthesizerDelegate {
  var onFinish: (() -> Void)?
  var onRange: ((NSRange) -> Void)?

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    onFinish?()
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    onFinish?()
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                         willSpeakRangeOfSpeechString characterRange: NSRange,
                         utterance: AVSpeechUtterance) {
    onRange?(characterRange)
  }
}
