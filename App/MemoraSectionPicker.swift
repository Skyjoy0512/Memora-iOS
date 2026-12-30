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
  /// Optional number for each item; zero and missing values hide the badge.
  var counts: [Item: Int] = [:]
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.memoraAuroraActive) private var auroraActive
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
      .background(Capsule().fill(.memoraChip))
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
      withAnimation(reduceMotion ? nil : .interpolatingSpring(stiffness: 260, damping: 24)) {
        selection = item
      }
    } label: {
      HStack(spacing: counts[item, default: 0] > 0 ? MemoraSpacing.xxs : 0) {
        Text(title(item))
          .font(compact
            ? MemoraTypography.secondary.weight(selection == item ? .semibold : .regular)
            : MemoraTypography.body.weight(selection == item ? .semibold : .regular))
          .foregroundStyle(selection == item || auroraActive
            ? AnyShapeStyle(MemoraPalette.textPrimary) : AnyShapeStyle(.memoraQuiet))
          .lineLimit(1)
          .fixedSize(horizontal: true, vertical: false)
        MemoraSectionCountBadge(count: counts[item, default: 0])
      }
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
    .accessibilityValue(counts[item, default: 0] > 0 ? "\(counts[item, default: 0])件" : "")
  }
}

private struct MemoraSectionCountBadge: View {
  var count: Int

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var popScale: CGFloat = 1
  @State private var textScale: CGFloat = 1

  var body: some View {
    Group {
      if count > 0 {
        Text("\(count)")
          .font(MemoraTypography.metadata.monospacedDigit().weight(.semibold))
          .foregroundStyle(MemoraPalette.actionLabel)
          .scaleEffect(textScale)
          .frame(minWidth: count > 9 ? MemoraSpacing.xxl : 18, minHeight: 18)
          .background(MemoraPalette.action, in: Capsule())
          .scaleEffect(popScale)
      }
    }
    .onChange(of: count) { old, new in
      guard !reduceMotion, old == 0, new > 0 else { return }
      popScale = 0.01
      textScale = 1.12
      withAnimation(.spring(duration: 0.32, bounce: 0.35)) { popScale = 1 }
      withAnimation(.easeOut(duration: 0.24)) { textScale = 1 }
    }
    .accessibilityHidden(true)
  }
}
