import SwiftUI

/// Pictures about people: who does what, who wants what, who agrees. Only what
/// was said is shown; no score, no order of merit.
struct SummaryPeopleDrawing: View {
  var view: SummaryView
  var ink: SummaryViewInk

  var body: some View {
    switch view.kind {
    case .roles: roles
    case .shares: shares
    case .wishes: wishes
    case .forAgainst: forAgainst
    default: peopleDay
    }
  }

  private func face(_ name: String, size: CGFloat, onStrong: Bool = false) -> some View {
    PersonAvatar(name: name, size: size)
      .summaryFaceInk(onStrong ? ink : nil)
  }

  // MARK: - 人と役割

  private var roles: some View {
    let decider = view.items.first { $0.state == .now }
    let rest = view.items.filter { $0 != decider }
    return HStack(alignment: .center, spacing: MemoraSpacing.lg) {
      VStack(alignment: .leading, spacing: MemoraSpacing.md) {
        ForEach(Array(rest.enumerated()), id: \.offset) { index, item in
          HStack(spacing: MemoraSpacing.md) {
            face(item.label ?? "", size: 40)
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text(item.label ?? "")
                .font(MemoraTypography.secondary.weight(.semibold))
                .foregroundStyle(ink.text)
              Text(item.value ?? "")
                .font(MemoraTypography.metadata)
                .foregroundStyle(ink.sub)
            }
            .fixedSize(horizontal: false, vertical: true)
          }
          .summaryPart(index)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if let decider {
        VStack(spacing: MemoraSpacing.sm) {
          face(decider.label ?? "", size: 64, onStrong: true)
          Text(decider.label ?? "")
            .font(MemoraTypography.rowTitle)
          Text(decider.value ?? "")
            .font(MemoraTypography.metadata)
            .opacity(0.75)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(MemoraSpacing.lg)
        .frame(maxWidth: .infinity)
        .summaryTile(.strong, ink: ink, radius: MemoraRadius.source)
        .summaryPart(rest.count + 1, isNow: true)
      }
    }
  }

  // MARK: - だれが何をするか

  private var shares: some View {
    let groups = view.groups
    let columns = Array(repeating: GridItem(.flexible(), spacing: MemoraSpacing.sm, alignment: .top), count: min(max(groups.count, 1), 3))
    return LazyVGrid(columns: columns, spacing: MemoraSpacing.sm) {
      ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
        let isOwn = group.items.contains { $0.state == .now }
        VStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
          face(group.name, size: 40, onStrong: isOwn)
          Text(group.name)
            .font(MemoraTypography.secondary.weight(.semibold))
          ForEach(Array(group.items.enumerated()), id: \.offset) { _, item in
            Text(item.name)
              .font(MemoraTypography.metadata)
          }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, MemoraSpacing.md)
        .padding(.horizontal, MemoraSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .top)
        .summaryTile(isOwn ? .strong : .weak, ink: ink)
        .summaryPart(index, isNow: isOwn)
      }
    }
  }

  // MARK: - それぞれの希望

  private var wishes: some View {
    VStack(spacing: MemoraSpacing.sm) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        HStack(spacing: MemoraSpacing.md) {
          VStack(spacing: MemoraSpacing.xxs) {
            face(item.label ?? "", size: 36)
            Text(item.label ?? "")
              .summaryType(.tiny)
              .foregroundStyle(ink.sub)
              .lineLimit(1)
          }
          .frame(width: 56)
          Text(item.value ?? "")
            .font(MemoraTypography.secondary.weight(.medium))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, MemoraSpacing.md)
            .padding(.vertical, MemoraSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .summaryTile(.weak, ink: ink)
        }
        .summaryPart(index)
      }
    }
  }

  // MARK: - 賛成と反対

  private var forAgainst: some View {
    let sides = ["賛成", "反対", "まだ"].compactMap { name in view.groups.first { $0.name == name } }
    return HStack(alignment: .top, spacing: MemoraSpacing.md) {
      ForEach(Array(sides.enumerated()), id: \.offset) { index, side in
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Text("\(side.name) \(side.items.count)人")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(ink.text)
          FlowLayout(spacing: MemoraSpacing.sm, lineSpacing: MemoraSpacing.sm) {
            ForEach(Array(side.items.enumerated()), id: \.offset) { place, item in
              VStack(spacing: MemoraSpacing.xxs) {
                face(item.label ?? "", size: 40)
                Text(item.label ?? "")
                  .summaryType(.tiny)
                  .foregroundStyle(ink.sub)
                  .lineLimit(1)
              }
              .summaryPart(index * 2 + place)
            }
          }
        }
        .padding(MemoraSpacing.md)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous).fill(ink.weak))
      }
    }
  }

  // MARK: - 人ごとの一日

  private var peopleDay: some View {
    VStack(spacing: MemoraSpacing.xs) {
      ForEach(Array(view.groups.enumerated()), id: \.offset) { index, group in
        let differs = group.items.contains { $0.state == .alert }
        VStack(alignment: .leading, spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
          Text(group.name)
            .font(MemoraTypography.secondary.weight(.semibold))
          FlowLayout(spacing: MemoraSpacing.lg, lineSpacing: MemoraSpacing.xs) {
            ForEach(Array(group.items.enumerated()), id: \.offset) { _, item in
              HStack(spacing: MemoraSpacing.xs) {
                Text(item.label ?? "")
                  .opacity(0.72)
                Text(item.state == .notSeen ? "まだ" : (item.value ?? ""))
                  .fontWeight(item.state == .alert ? .semibold : .regular)
                  .underline(item.state == .alert)
              }
              .font(MemoraTypography.metadata)
            }
          }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, MemoraSpacing.md)
        .padding(.vertical, MemoraSpacing.sm + MemoraSpacing.xxs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .summaryTile(differs ? .strong : .weak, ink: ink)
        .summaryPart(index, isNow: differs)
      }
    }
  }
}

extension View {
  /// A face on a filled box is drawn in the box's colours, not the page's.
  @ViewBuilder
  func summaryFaceInk(_ ink: SummaryViewInk?) -> some View {
    if let ink {
      environment(\.memoraInk, MemoraToneInk(tone: .suna, surface: ink.strong, text: ink.onStrong,
                                             sub: ink.onStrong, mark: ink.onStrong, hasLightText: false))
    } else {
      self
    }
  }
}
