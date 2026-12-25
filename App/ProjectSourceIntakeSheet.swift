import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// The source intake for a project. Every real capture path the app has is
/// offered here; nothing is shown that cannot run. The sheet only records the
/// choice, then leaves the project screen in place.
struct ProjectSourceIntakeSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var projectID: UUID
  @State private var isPickingFiles = false
  @State private var isPickingPhotos = false
  @State private var isAddingNote = false
  @State private var isChoosingLibraryItems = false
  @State private var photos: [PhotosPickerItem] = []
  @State private var isImportingPhotos = false

  private enum Item: String, CaseIterable, Identifiable {
    case library, recording, onlineMeeting, link, files, photos, note

    var id: Self { self }

    var title: String {
      switch self {
      case .library: "ライブラリから追加"
      case .recording: "録音する"
      case .onlineMeeting: "オンライン会議を録音"
      case .link: "Web・YouTubeリンク"
      case .files: "ファイル"
      case .photos: "写真"
      case .note: "テキスト・メモ"
      }
    }

    var icon: MemoraIcon {
      switch self {
      case .library: .folder
      case .recording: .waveform
      case .onlineMeeting: .video
      case .link: .link
      case .files: .doc
      case .photos: .photoOnRectangle
      case .note: .squareAndPencil
      }
    }

    var detail: String {
      switch self {
      case .library: "保存済みの記録や資料をこのフォルダに追加します。元の保存先には残ります。"
      case .recording: "このiPhoneのマイクで録音し、このフォルダに保存します。"
      case .onlineMeeting: "スピーカーで再生する会議の音声を録音します。"
      case .link: "URLを保存し、本文を読み取ってAIが参照できるようにします。"
      case .files: "PDFや文書、音声などを取り込みます。"
      case .photos: "写真を追加し、文字を読み取ります。"
      case .note: "メモを書き、必要ならリンクやファイルを添えます。"
      }
    }
  }

  private var items: [Item] {
    Item.allCases.filter { $0 != .onlineMeeting || FeatureFlags.isOnlineMeetingCaptureEnabled }
  }

  var body: some View {
    NavigationStack {
      MemoraList {
        Section {
          Text(model.space(id: projectID)?.name ?? "フォルダ")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        Section {
          ForEach(items) { item in
            Button {
              select(item)
            } label: {
              HStack(spacing: MemoraSpacing.md) {
                Image(icon: item.icon, size: 22)
                  .frame(width: 28)
                  .foregroundStyle(MemoraPalette.textPrimary)
                VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                  Text(item.title)
                    .font(MemoraTypography.body)
                    .foregroundStyle(MemoraPalette.textPrimary)
                  Text(item.detail)
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
              }
              .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.title)
            .accessibilityHint(item.detail)
            .disabled(model.isImporting || model.isRestoring || model.isStoreProtected || model.currentTeamID != nil)
          }
        }
      }
      .navigationTitle("ソースを追加")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
      .sheet(isPresented: $isChoosingLibraryItems) {
        ProjectFilePickerSheet(spaceID: projectID)
      }
      .sheet(isPresented: $isAddingNote) {
        ProjectSourceAddSheet(projectID: projectID) {
          isAddingNote = false
          dismiss()
        }
      }
      .fileImporter(isPresented: $isPickingFiles, allowedContentTypes: [.data], allowsMultipleSelection: true) { result in
        guard case .success(let urls) = result else { return }
        importFiles(urls)
      }
      .photosPicker(isPresented: $isPickingPhotos, selection: $photos, maxSelectionCount: 6, matching: .images)
      .onChange(of: photos) { _, selected in
        guard !selected.isEmpty else { return }
        let items = selected
        photos = []
        isImportingPhotos = true
        Task {
          defer { isImportingPhotos = false }
          guard let context = LocalImportContext(projectID: projectID, in: model) else { return }
          await model.importCapturePhotos(items, context: context)
          dismiss()
        }
      }
      .overlay {
        if isImportingPhotos {
          MemoraLoadingLabel(label: "取り込んでいます…")
            .padding()
            .memoraGlass(in: RoundedRectangle(cornerRadius: MemoraRadius.card))
        }
      }
    }
    .presentationDetents([.large])
  }

  private func select(_ item: Item) {
    guard let context = LocalImportContext(projectID: projectID, in: model) else {
      model.importErrorMessage = "この保存先には追加できません。画面を開き直してください。"
      return
    }
    InteractionFeedback.shared.send(.tap)
    switch item {
    case .library:
      isChoosingLibraryItems = true
    case .recording:
      dismiss()
      Task { await model.startCapture(spaceID: projectID, context: context) }
    case .onlineMeeting:
      dismiss()
      Task { await model.performCaptureMenuAction(.onlineMeeting, projectID: projectID) }
    case .link, .note:
      isAddingNote = true
    case .files:
      isPickingFiles = true
    case .photos:
      isPickingPhotos = true
    }
  }

  private func importFiles(_ urls: [URL]) {
    Task {
      for url in urls {
        let context = LocalImportContext(projectID: projectID, in: model)
        _ = await model.importInformationFile(url, context: context)
      }
      if model.importErrorMessage == nil { dismiss() }
    }
  }
}
