import SwiftUI

/// One content-level section switcher shared by folder, record, task, dialer,
/// capture and selector surfaces. It replaces the older text tab bar so the
/// same roles, colors and accessible menu behavior apply everywhere.
struct MemoraSectionPicker<Item: Hashable>: View {
  var items: [Item]
  @Binding var selection: Item
  var title: (Item) -> String
  /// Set on compact rows that must hold more titles than the default measure.
  var compact = false
  var horizontalPadding: CGFloat = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Namespace private var selectionNamespace

  var body: some View {
    if typeSize.isAccessibilitySize {
      Picker("表示する項目", selection: $selection) {
        ForEach(items, id: \.self) { item in
          Text(title(item)).tag(item)
        }
      }
      .pickerStyle(.menu)
      .labelsHidden()
      .tint(MemoraPalette.textPrimary)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
      .padding(.horizontal, horizontalPadding)
    } else {
      ScrollViewReader { proxy in
        ScrollView(.horizontal) {
          HStack(spacing: MemoraSpacing.xs) {
            ForEach(items, id: \.self) { item in
              Button {
                guard selection != item else { return }
                InteractionFeedback.shared.send(.selection)
                withAnimation(reduceMotion ? nil : MemoraMotion.control) {
                  selection = item
                }
              } label: {
                Text(title(item))
                  .font(compact
                    ? MemoraTypography.secondary.weight(selection == item ? .semibold : .regular)
                    : MemoraTypography.body.weight(selection == item ? .semibold : .regular))
                  .foregroundStyle(selection == item
                    ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
                  .lineLimit(1)
                  .fixedSize(horizontal: true, vertical: false)
                  .padding(.horizontal, compact ? MemoraSpacing.sm : MemoraSpacing.lg)
                  .frame(minHeight: MemoraSpacing.touchTarget)
                  .background {
                    if selection == item {
                      Capsule()
                        .fill(MemoraPalette.selection)
                        .matchedGeometryEffect(id: "selection", in: selectionNamespace)
                    }
                  }
                  .contentShape(Capsule())
              }
              .buttonStyle(MemoraQuietButtonStyle())
              .id(item)
              .accessibilityAddTraits(selection == item ? .isSelected : [])
            }
          }
          .padding(.horizontal, horizontalPadding)
        }
        .scrollIndicators(.hidden)
        .onChange(of: selection, initial: true) { _, value in
          proxy.scrollTo(value, anchor: .center)
        }
      }
    }
  }
}
