#if DEBUG
import SwiftUI

struct IntelligenceMotionLabSliderRow: View {
  var title: String
  @Binding var value: Double
  var range: ClosedRange<Double>
  var suffix = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Text(title)
        Spacer(minLength: MemoraSpacing.sm)
        Text(formatted)
          .font(MemoraTypography.metadata.monospacedDigit())
          .foregroundStyle(.secondary)
      }
      Slider(value: $value, in: range)
        .accessibilityLabel(title)
        .accessibilityValue(formatted)
    }
    .padding(.vertical, 2)
  }

  private var formatted: String {
    String(format: "%.2f", value) + suffix
  }
}
#endif
