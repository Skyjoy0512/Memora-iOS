import SwiftUI

/// One summary section whose heading folds its content away. What is folded is
/// remembered per section, so a section the user does not read stays closed on
/// every meeting.
struct CollapsibleInsightSection<Content: View>: View {
  var section: MeetingInsightSection
  var showsDivider = true
  @ViewBuilder var content: Content

  @AppStorage private var isCollapsed: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(
    _ section: MeetingInsightSection,
    showsDivider: Bool = true,
    @ViewBuilder content: () -> Content
  ) {
    self.section = section
    self.showsDivider = showsDivider
    self.content = content()
    _isCollapsed = AppStorage(wrappedValue: section != .summary, "meetingInsight.collapsed.\(section.rawValue)")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      if showsDivider {
        Divider()
          .padding(.bottom, MemoraSpacing.sm)
      }

      Button {
        withAnimation(reduceMotion ? nil : .interpolatingSpring(stiffness: 210, damping: 21)) {
          isCollapsed.toggle()
        }
      } label: {
        HStack(spacing: 8) {
          Text(section.title)
            .font(MemoraTypography.sectionHeading.bold())
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: 8)
          MemoraOpenArrow(isOpen: !isCollapsed)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityValue(isCollapsed ? "折りたたみ" : "展開")
      .accessibilityHint(isCollapsed ? "タップして表示" : "タップして非表示")
      .accessibilityAddTraits(.isHeader)

      if !isCollapsed {
        content
          .transition(.asymmetric(
            insertion: .opacity.combined(with: .offset(y: -4)),
            removal: .opacity))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
