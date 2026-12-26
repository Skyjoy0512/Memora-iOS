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
    case .newNote: "ノートと資料を追加"
    }
  }

  var subtitle: String? {
    switch self {
    case .recording: "このiPhoneのマイクで録音します"
    case .importAudio: "保存済みの音声ファイルを読み込みます"
    case .onlineMeeting: "会議URLから録音を開始"
    case .newNote: "ノート、リンク、ファイル、写真"
    default: nil
    }
  }

  var icon: MemoraIcon {
    switch self {
    case .camera: .camera
    case .photos: .photoOnRectangle
    case .files: .doc
    case .link: .link
    case .recording: .mic
    case .importAudio: .squareAndArrowDown
    case .onlineMeeting: .video
    case .newNote: .squareAndPencil
    }
  }
}
