enum CaptureSheetAction: CaseIterable, Identifiable {
  case camera, photos, files, link
  case recording, importAudio, onlineMeeting, newNote

  var id: Self { self }

  var title: String {
    switch self {
    case .camera: "カメラ"
    case .photos: "写真"
    case .files: "ファイル"
    case .link: "リンク"
    case .recording: "録音する"
    case .importAudio: "音声を取り込む"
    case .onlineMeeting: "オンライン会議を録音"
    case .newNote: "ノートを追加"
    }
  }

  var subtitle: String? {
    switch self {
    case .recording: "会議や会話をその場で記録"
    case .importAudio: "保存済みの音声ファイルを追加"
    case .onlineMeeting: "会議URLから録音を開始"
    case .newNote: "テキストで新しい記録を作成"
    default: nil
    }
  }

  var icon: MemoraIcon {
    switch self {
    case .camera: .camera
    case .photos: .photoOnRectangle
    case .files: .doc
    case .link: .link
    case .recording: .waveform
    case .importAudio: .squareAndArrowDown
    case .onlineMeeting: .video
    case .newNote: .squareAndPencil
    }
  }
}
