import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// The source intake for a project. Every real capture path the app has is
/// offered here; nothing is shown that cannot run. The sheet only records the
/// choice, then leaves the project screen in place.
struct ProjectSourceIntakeSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var typeSize
  var projectID: UUID
  @State private var selectedFolderID: UUID?
  @State private var isPickingFiles = false
  @State private var isPickingPhotos = false
  @State private var isAddingNote = false
  @State private var isChoosingLibraryItems = false
  @State private var photos: [PhotosPickerItem] = []
  @State private var isImportingPhotos = false

  private enum Item: String, CaseIterable, Identifiable {
    case note, link, files, photos, library, recording, onlineMeeting

    var id: Self { self }

    var title: String {
      switch self {
      case .note: "ノートを書く"
      case .link: "リンクを貼る"
      case .files: "ファイルを選ぶ"
      case .photos: "写真を選ぶ"
      case .library: "ライブラリから選ぶ"
      case .recording: "録音する"
      case .onlineMeeting: "オンライン会議を録音"
      }
    }

    var icon: MemoraIcon {
      switch self {
      case .note: .squareAndPencil
      case .link: .link
      case .files: .doc
      case .photos: .photo
      case .library: .rectangleStack
      case .recording: .waveform
      case .onlineMeeting: .video
      }
    }

    var detail: String {
      switch self {
      case .note: "会議のメモや、思いついたこと"
      case .link: "Webページ、動画"
      case .files: "PDF、Word、PowerPoint、Excel"
      case .photos: "写っている文字も読み取ります"
      case .library: "もう入れてある資料を、ここでも使う"
      case .recording: "このiPhoneのマイクで録音し、このフォルダに保存します。"
      case .onlineMeeting: "スピーカーで再生する会議の音声を録音します。"
      }
    }
  }

  private var items: [Item] {
    Item.allCases.filter { $0 != .onlineMeeting || FeatureFlags.isOnlineMeetingCaptureEnabled }
  }

  private var destinationID: UUID { selectedFolderID ?? projectID }

  var body: some View {
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          header
          placeCard
          VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
              row(item)
              if index < items.count - 1 { MemoraRowDivider() }
            }
          }
          .memoraEnter()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
    }
    .memoraScreenEntrance()
    .sheet(isPresented: $isChoosingLibraryItems) {
      ProjectFilePickerSheet(spaceID: destinationID)
    }
    .sheet(isPresented: $isAddingNote) {
      ProjectSourceAddSheet(projectID: destinationID) {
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
        guard let context = LocalImportContext(projectID: destinationID, in: model) else { return }
        await model.importCapturePhotos(items, context: context)
        dismiss()
      }
    }
    .overlay {
      if isImportingPhotos {
        MemoraLoadingLabel(label: "取り込んでいます…", immediate: true)
          .padding()
          .memoraGlass(in: RoundedRectangle(cornerRadius: MemoraRadius.card))
      }
    }
    .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.fraction(0.86), .large])
    .presentationDragIndicator(.visible)
    .presentationBackground(MemoraPalette.background)
  }

  private var header: some View {
    ZStack {
      Text("ノートと資料")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      HStack {
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
        } label: {
          Image(icon: .xmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("閉じる")
        Spacer(minLength: 0)
      }
    }
  }

  private var placeCard: some View {
    HStack(spacing: MemoraSpacing.md) {
      Text("入れる場所")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      Text(model.space(id: destinationID)?.name ?? "フォルダ")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(1)
      Menu {
        ForEach(model.spaces) { space in
          Button(space.name) { selectedFolderID = space.id }
        }
      } label: {
        Text("変更")
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("入れる場所を変更")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: 52)
    .background(MemoraPalette.card,
                in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .memoraEnter()
  }

  private func row(_ item: Item) -> some View {
    Button {
      select(item)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: item.icon, size: 24)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 44, height: 44)
          .background(MemoraPalette.selection,
                      in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(item.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(item.detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        MemoraDisclosureArrow()
      }
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel(item.title)
    .accessibilityHint(item.detail)
    .disabled(model.isImporting || model.isRestoring || model.isStoreProtected || model.currentTeamID != nil)
    .memoraEnter()
  }

  private func select(_ item: Item) {
    guard let context = LocalImportContext(projectID: destinationID, in: model) else {
      model.importErrorMessage = "この保存先には追加できません。画面を開き直してください。"
      return
    }
    InteractionFeedback.shared.send(.tap)
    switch item {
    case .library:
      isChoosingLibraryItems = true
    case .recording:
      dismiss()
      Task { await model.startCapture(spaceID: destinationID, context: context) }
    case .onlineMeeting:
      dismiss()
      Task { await model.performCaptureMenuAction(.onlineMeeting, projectID: destinationID) }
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
        let context = LocalImportContext(projectID: destinationID, in: model)
        _ = await model.importInformationFile(url, context: context)
      }
      if model.importErrorMessage == nil { dismiss() }
    }
  }
}
