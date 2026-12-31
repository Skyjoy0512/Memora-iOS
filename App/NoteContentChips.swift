import SwiftUI

/// "決まった 3・宿題 3・まだ 1・話題 4": what the note holds, and a way there.
struct NoteContentChips: View {
  struct Chip: Identifiable, Equatable {
    var target: NoteContentTarget
    var title: String
    var count: Int
    var id: NoteContentTarget { target }
  }

  var chips: [Chip]
  var open: (NoteContentTarget) -> Void

  var body: some View {
    FlowLayout(spacing: MemoraSpacing.sm, lineSpacing: MemoraSpacing.sm) {
      ForEach(chips) { chip in
        Button {
          InteractionFeedback.shared.send(.selection)
          open(chip.target)
        } label: {
          HStack(spacing: MemoraSpacing.xs) {
            Text(chip.title)
            Text("\(chip.count)")
              .fontWeight(.semibold)
              .monospacedDigit()
          }
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textPrimary)
          .padding(.horizontal, MemoraSpacing.md + MemoraSpacing.xxs)
          .frame(minHeight: 40)
          .background(MemoraPalette.card, in: Capsule())
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(chip.title)、\(chip.count)件")
        .accessibilityHint("その場所へ移動します")
      }
    }
  }
}

enum NoteContentTarget: Hashable { case decisions, tasks, questions, talk, figures }
