import SwiftUI
import UniformTypeIdentifiers

/// A shared creation menu beside the Ask AI field. Presentation
/// stays mounted while typing so a file picker cannot disappear with its label.
struct CaptureFloatingButtons: View {
  static let controlSize: CGFloat = 52

  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var spaceID: UUID?
  var isVisible = true
  var collapseState: RootTabScrollState? = nil
  var includesProjectCreation = false
  var onOpenCaptureMenu: () -> Void = {}
  @State private var isDialogPresented = false
  @State private var isFileImporterPresented = false
  @State private var importContext: LocalImportContext?

  var body: some View {
    // The presentation host survives keyboard/picker changes. Only the visual
    // menus are removed, with no native-glass fade or zero-size interpolation.
    let isAccessibilityHidden = !isVisible || (collapseState?.isCollapsed ?? false)
    Color.clear
      .frame(width: Self.controlSize, height: Self.controlSize)
      .overlay {
        if isVisible {
          menus(isAccessibilityHidden: isAccessibilityHidden)
            .transition(reduceMotion ? .identity : .opacity)
        }
      }
      .animation(nil, value: isVisible)
      .buttonStyle(.plain)
      .tint(MemoraPalette.textPrimary)
      .disabled(model.isRestoring || model.isStoreProtected || model.currentTeamID != nil)
      .confirmationDialog("新しいファイル", isPresented: $isDialogPresented, titleVisibility: .visible) {
        CaptureMenuPopover(spaceID: spaceID, includesProjectCreation: includesProjectCreation, onSelect: select)
      }
      .fileImporter(isPresented: $isFileImporterPresented, allowedContentTypes: [.audio]) { result in
        let context = importContext
        importContext = nil
        switch result {
        case .success(let url):
          Task { await model.importInformationFile(url, context: context) }
        case .failure(let error):
          guard (error as NSError).code != NSUserCancelledError else { return }
          model.importErrorMessage = "ファイルを選択できませんでした。もう一度お試しください。"
        }
      }
      .onChange(of: model.isCaptureSourcePresented) { _, presented in
        if !presented {
          isDialogPresented = false
        } else if !model.isToolsPresented {
          isDialogPresented = true
        }
      }
      .onChange(of: isDialogPresented) { _, presented in
        if !presented { model.isCaptureSourcePresented = false }
      }
  }

  private func menus(isAccessibilityHidden: Bool) -> some View {
    Button(action: onOpenCaptureMenu) {
      menuLabel("追加メニュー", icon: .plus)
    }
    .buttonStyle(.plain)
    .allowsHitTesting(!isAccessibilityHidden)
    .accessibilityHidden(isAccessibilityHidden)
    .accessibilityLabel(Text(isAccessibilityHidden ? "" : "追加メニュー"))
  }

  private func menuLabel(_ title: LocalizedStringKey, icon: MemoraIcon) -> some View {
    Label(title, icon: icon, size: 22)
      .labelStyle(.iconOnly)
      .frame(width: Self.controlSize, height: Self.controlSize)
      .contentShape(Circle())
      .memoraGlass(in: Circle(), interactive: true, backed: false)
  }

  private func select(_ action: CaptureAction) {
    InteractionFeedback.shared.send(.tap)
    if action == .newChat, let spaceID {
      if let id = model.createProjectChat(projectID: spaceID) { model.openProjectChat(id) }
    } else if action == .importAudio {
      importContext = LocalImportContext(projectID: spaceID, in: model)
      guard importContext != nil else {
        model.importErrorMessage = "この保存先には取り込めません。画面を開き直してください。"
        return
      }
      isFileImporterPresented = true
    } else {
      let destinationID = spaceID
      Task { await model.performCaptureMenuAction(action, projectID: destinationID) }
    }
  }
}
