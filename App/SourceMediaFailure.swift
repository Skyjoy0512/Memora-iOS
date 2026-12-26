import Foundation

enum SourceMediaFailure: LocalizedError {
  case capacity, stagingLimit, invalidTemporaryFile, exportTooLarge
  case invalidDuration, invalidTranscript, transcriptTooLarge
  case thermalDeferred
  /// The silent parts of the recording could not be removed.
  case trimmingFailed

  var errorDescription: String? {
    switch self {
    case .capacity: "音声の準備に使う空き容量が足りません。空き容量を増やして、もう一度お試しください。元のファイルは残っています。"
    case .stagingLimit: "音声の準備用データが上限に達しています。処理の完了後、少し待って、もう一度お試しください。元のファイルは残っています。"
    case .invalidTemporaryFile: "音声を準備できませんでした。元のファイルは残っています。もう一度お試しください。"
    case .exportTooLarge: "変換後の音声が解析上限（100MB）を超えました。音声を短く分けて追加してください。元のファイルは残っています。"
    case .invalidDuration: "この音声を解析できません。24時間以内の再生可能なファイルを追加してください。元のファイルは残っています。"
    case .invalidTranscript: "文字起こしの時刻を確認できませんでした。元のファイルは残っています。もう一度お試しください。"
    case .transcriptTooLarge: "文字起こしが保存できる本文量を超えました。音声を短く分けて追加してください。元のファイルは残っています。"
    case .trimmingFailed: "無音の部分を取り除けませんでした。元の音声のまま文字起こしを続けます。"
    case .thermalDeferred: "端末の温度が高いため音声の解析を保留しました。温度が下がってから、もう一度お試しください。元のファイルは残っています。"
    }
  }
}
