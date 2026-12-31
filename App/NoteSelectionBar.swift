import SwiftUI

/// The bottom action bar shared by note selections. It replaces the root tabs
/// and composer, so the four actions have the full width in one glass capsule.
struct NoteSelectionBar: View {
  var count: Int
  var onMove: () -> Void
  var onShare: () -> Void
  var onAsk: () -> Void
  var onDelete: () -> Void

  var body: some View {
    HStack(spacing: MemoraSpacing.xs) {
      action("移す", icon: .folder, isEnabled: count > 0, action: onMove)
      action("共有", icon: .squareAndArrowUp, isEnabled: count > 0, action: onShare)
      action("Memoraに聞く", icon: .chatBubble, isEnabled: count > 0, action: onAsk)
      action("消す", icon: .trash, isDestructive: true, isEnabled: count > 0, action: onDelete)
    }
    .padding(MemoraSpacing.sm)
    .memoraGlass(in: Capsule())
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.sm)
    .background(MemoraPalette.background, ignoresSafeAreaEdges: .bottom)
    .transition(.move(edge: .bottom).combined(with: .opacity))
  }

  private func action(_ title: String, icon: MemoraIcon, isDestructive: Bool = false,
                      isEnabled: Bool, action: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      VStack(spacing: MemoraSpacing.xs) {
        Image(icon: icon, size: 20)
        Text(title)
          .font(MemoraTypography.metadata.weight(.medium))
          .lineLimit(1)
      }
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
      .foregroundStyle(isDestructive ? AnyShapeStyle(MemoraPalette.danger) : AnyShapeStyle(MemoraPalette.textPrimary))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!isEnabled)
    .accessibilityLabel(title)
    .accessibilityValue("\(count)件を選択")
  }
}

struct NoteSharePayload: Identifiable {
  let id = UUID()
  var items: [Any]
}

enum NoteSelectionActions {
  /// Hands the selected notes to Ask AI as mentions, without sending a paid
  /// request. The person can finish the question in the composer.
  @MainActor
  static func ask(about ids: Set<UUID>, in model: MemoraModel) {
    let notes = model.meetings.filter { ids.contains($0.id) }
    guard !notes.isEmpty else { return }
    model.startNewAIChat()
    model.composerDraft = ""
    model.composerMentions = []
    model.selectedTab = .askAI
    model.isToolsPresented = false
    model.isFileSelectionActive = false
    for note in notes {
      model.appendComposerMention(pluginID: "record:\(note.id.uuidString)", label: note.displayTitle)
    }
    if model.composerDraft.isEmpty { model.composerDraft = "について教えて" }
  }

  @MainActor
  static func sharePayload(for ids: Set<UUID>, in model: MemoraModel) -> NoteSharePayload? {
    let notes = model.meetings.filter { ids.contains($0.id) }
    guard !notes.isEmpty else { return nil }
    return NoteSharePayload(items: notes.map { note in
      MeetingShareItem(subject: note.datedListTitle, text: MeetingShareText.make(meeting: note, in: model))
    })
  }
}
