import SwiftUI

struct MemoraSectionPicker<Item: Hashable>: View {
  var items: [Item]
  @Binding var selection: Item
  var title: (Item) -> String
  /// Set on compact rows that must hold more titles than the default measure.
  var compact = false
  /// Recording details use a filled track with a lifted selected segment.
  var showsTrack = false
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
    } else if showsTrack {
      HStack(spacing: 0) {
        ForEach(items, id: \.self) { item in
          pickerButton(item, fillsWidth: true)
            .id(item)
        }
      }
      .padding(MemoraSpacing.xxs)
      .background(Capsule().fill(MemoraPalette.secondaryBackground))
      .padding(.horizontal, horizontalPadding)
    } else {
      ScrollViewReader { proxy in
        ScrollView(.horizontal) {
          HStack(spacing: MemoraSpacing.xs) {
            ForEach(items, id: \.self) { item in
              pickerButton(item, fillsWidth: false)
                .id(item)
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

  private func pickerButton(_ item: Item, fillsWidth: Bool) -> some View {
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
        .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: MemoraSpacing.touchTarget)
        .background {
          if selection == item {
            Capsule()
              .fill(showsTrack ? MemoraPalette.card : MemoraPalette.selection)
              .matchedGeometryEffect(id: "selection", in: selectionNamespace)
          }
        }
        .contentShape(Capsule())
    }
    .buttonStyle(MemoraQuietButtonStyle())
    .accessibilityAddTraits(selection == item ? .isSelected : [])
  }
}
