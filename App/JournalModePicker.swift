import SwiftUI

/// The day / week / month switch. It sits on one quiet surface and the chosen
/// pill moves between the three words without changing the track.
struct JournalModePicker: View {
  @Binding var mode: JournalMode
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Namespace private var selectionNamespace

  var body: some View {
    if typeSize.isAccessibilitySize {
      Picker("表示する項目", selection: Binding(
        get: { mode },
        set: { newMode in
          guard newMode != mode else { return }
          InteractionFeedback.shared.send(.selection)
          mode = newMode
        }
      )) {
        ForEach(JournalMode.allCases, id: \.self) { item in
          Text(item.title).tag(item)
        }
      }
      .pickerStyle(.menu)
      .labelsHidden()
      .tint(MemoraPalette.textPrimary)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
      .accessibilityLabel("表示する項目")
    } else {
      track
    }
  }

  private var track: some View {
    HStack(spacing: 0) {
      ForEach(JournalMode.allCases, id: \.self) { item in
        Button {
          guard mode != item else { return }
          InteractionFeedback.shared.send(.selection)
          withAnimation(reduceMotion ? nil : MemoraMotion.control) {
            mode = item
          }
        } label: {
          Text(item.title)
            .font(MemoraTypography.secondary.weight(mode == item ? .semibold : .regular))
            .foregroundStyle(mode == item ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget - MemoraSpacing.xs)
            .background {
              if mode == item {
                Capsule()
                  .fill(MemoraPalette.card)
                  .matchedGeometryEffect(id: "journal.mode", in: selectionNamespace)
              }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(mode == item ? .isSelected : [])
        .accessibilityLabel(Text(item.title))
      }
    }
    .padding(MemoraSpacing.xxs)
    .background(Capsule().fill(MemoraPalette.selection))
    .frame(height: MemoraSpacing.touchTarget)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: mode)
  }
}
