import SwiftUI

struct MemoraMenuPickerOption<Value: Hashable>: Identifiable {
  var value: Value
  var title: String
  var isEnabled = true

  var id: Value { value }
}

/// A settings/sheet picker row with the current value in secondary text and
/// the shared up/down chevron. The whole row opens the native menu and applies
/// the shared form-row rhythm.
struct MemoraMenuPicker<Value: Hashable>: View {
  var title: String
  var subtitle: String? = nil
  @Binding var selection: Value
  var options: [MemoraMenuPickerOption<Value>]
  var identifier: String? = nil

  var body: some View {
    Menu {
      ForEach(options) { option in
        Button {
          guard option.value != selection else { return }
          InteractionFeedback.shared.send(.selection)
          selection = option.value
        } label: {
          if option.value == selection {
            Label(option.title, icon: .checkmark)
          } else {
            Text(option.title)
          }
        }
        .disabled(!option.isEnabled)
      }
    } label: {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: MemoraSpacing.md) {
          label
          Spacer(minLength: MemoraSpacing.sm)
          valueLabel
        }
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          label
          valueLabel
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .memoraFormRow()
    .accessibilityLabel(title)
    .accessibilityValue(selectedTitle)
    .accessibilityIdentifier(identifier ?? "memora.menuPicker.\(title)")
  }

  private var label: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      if let subtitle {
        Text(subtitle)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .multilineTextAlignment(.leading)
  }

  private var selectedTitle: String {
    options.first { $0.value == selection }?.title ?? ""
  }

  private var valueLabel: some View {
    HStack(spacing: MemoraSpacing.xs) {
      Text(selectedTitle)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(1)
      Image(icon: .chevronUpChevronDown, size: 16)
        .foregroundStyle(MemoraPalette.textSecondary)
        .accessibilityHidden(true)
    }
  }
}
