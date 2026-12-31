import SwiftUI

/// Figures that were said, drawn to scale. No axis, no gridline: the value is
/// written on the shape itself.
struct SummaryNumberDrawing: View {
  var view: SummaryView
  var ink: SummaryViewInk
  var isCompact: Bool

  var body: some View {
    switch view.kind {
    case .trend: trend
    case .breakdown: breakdown
    case .outOf: outOf
    case .range: range
    case .bigNumber: bigNumber
    case .remaining: remaining
    case .plannedActual: plannedActual
    default: timeBars
    }
  }

  private var largest: Double { max(view.items.compactMap(\.number).map(abs).max() ?? 1, 0.0001) }

  // MARK: - 続けて増えた・減った

  private var trend: some View {
    let full: CGFloat = isCompact ? 64 : 116
    return HStack(alignment: .bottom, spacing: isCompact ? MemoraSpacing.xs + MemoraSpacing.xxs : MemoraSpacing.sm) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let isNow = item.state == .now || (index == view.items.count - 1 && !view.items.contains { $0.state == .now })
        VStack(spacing: MemoraSpacing.xs) {
          Text(item.amount ?? "")
            .summaryType(isCompact ? .tiny : .small, weight: isNow ? .semibold : .medium)
            .monospacedDigit()
            .foregroundStyle(isNow ? ink.text : ink.sub)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
          UnevenRoundedRectangle(topLeadingRadius: MemoraRadius.small, topTrailingRadius: MemoraRadius.small, style: .continuous)
            .fill(isNow ? ink.strong : ink.weak)
            .frame(height: max(4, full * CGFloat(abs(item.number ?? 0) / largest)))
            .summaryBar(index, isVertical: true)
          Text(item.label ?? "")
            .summaryType(.tiny)
            .foregroundStyle(ink.sub)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
      }
    }
  }

  // MARK: - 内わけ

  private var breakdown: some View {
    let total = max(view.items.compactMap(\.number).reduce(0, +), 0.0001)
    return VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      GeometryReader { geometry in
        let gaps = MemoraSpacing.xxs * CGFloat(max(0, view.items.count - 1))
        HStack(spacing: MemoraSpacing.xxs) {
          ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
            RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous)
              .fill(ink.strong.opacity(shade(index)))
              .frame(width: max(6, (geometry.size.width - gaps) * CGFloat((item.number ?? 0) / total)))
              .summaryPart(index)
          }
        }
      }
      .frame(height: 40)
      VStack(spacing: MemoraSpacing.sm) {
        ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
          HStack(spacing: MemoraSpacing.sm) {
            Circle()
              .fill(ink.strong.opacity(shade(index)))
              .frame(width: 12, height: 12)
            Text(item.label ?? "")
              .font(index == 0 ? MemoraTypography.secondary.weight(.semibold) : MemoraTypography.secondary)
              .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.amount ?? "")
              .font(MemoraTypography.secondary.weight(index == 0 ? .semibold : .regular))
              .monospacedDigit()
          }
          .foregroundStyle(ink.text)
          .summaryPart(index + 1)
        }
      }
    }
  }

  private func shade(_ index: Int) -> Double { [1, 0.56, 0.36, 0.24, 0.16][min(index, 4)] }

  // MARK: - 何人のうち何人

  @ViewBuilder
  private var outOf: some View {
    let part = view.items.first, whole = view.items.last
    let count = Int(part?.number ?? 0), total = Int(whole?.number ?? 0)
    let isCountable = total <= 20 && Double(total) == whole?.number && Double(count) == part?.number
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      if isCountable {
        let size: CGFloat = isCompact ? 24 : 32
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(size), spacing: MemoraSpacing.sm), count: 5),
                  alignment: .leading, spacing: MemoraSpacing.sm) {
          ForEach(0..<total, id: \.self) { index in
            Group {
              if index < count {
                Circle().fill(ink.strong)
              } else {
                Circle().strokeBorder(ink.sub, lineWidth: 1.5)
              }
            }
            .frame(width: size, height: size)
            .summaryPart(index)
          }
        }
      } else {
        SummaryShareBar(share: (part?.number ?? 0) / max(whole?.number ?? 1, 0.0001), height: 18, color: ink.strong, index: 0)
          .background(Capsule().fill(ink.weak))
      }
      Text("\(whole?.amount ?? "")のうち\(part?.amount ?? "")")
        .font(MemoraTypography.metadata)
        .foregroundStyle(ink.sub)
    }
  }

  // MARK: - ちょうどいい所

  private var range: some View {
    let item = view.items.first
    let low = item?.start.map(SummaryViewValidator.figure) ?? "", high = item?.end.map(SummaryViewValidator.figure) ?? ""
    return VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text("\(low)〜\(high)\(item?.unit ?? "")")
        .summaryType(isCompact ? .sentence : .figure, weight: .semibold)
        .monospacedDigit()
        .foregroundStyle(ink.text)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
      // Where on the scale it sits was never said, so the mark stays centred.
      Capsule()
        .fill(ink.weak)
        .frame(height: 12)
        .overlay {
          RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous)
            .fill(ink.strong)
            .frame(width: isCompact ? 44 : 64, height: 20)
            .summaryPart(1, isNow: true)
        }
      if !isCompact, let note = item?.note {
        Text(note)
          .font(MemoraTypography.secondary)
          .foregroundStyle(ink.sub)
      }
    }
  }

  // MARK: - 大きな数ひとつ

  private var bigNumber: some View {
    let item = view.items.first
    return VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.xs) {
        Text(item?.number.map(SummaryViewValidator.figure) ?? "")
          .summaryType(isCompact ? .number : .giant, weight: .semibold)
          .monospacedDigit()
        Text(item?.unit ?? "")
          .summaryType(isCompact ? .strong : .sentence, weight: .semibold)
      }
      .foregroundStyle(ink.text)
      .lineLimit(1)
      .minimumScaleFactor(0.5)
      .summaryPart(0, isNow: true)
      if let label = [item?.label, isCompact ? nil : item?.note].compactMap({ $0 }).first {
        Text(label)
          .font(MemoraTypography.metadata)
          .foregroundStyle(ink.sub)
      }
    }
  }

  // MARK: - 残りの量

  private var remaining: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 64, maximum: 96), spacing: MemoraSpacing.sm, alignment: .top)],
              alignment: .leading, spacing: MemoraSpacing.md) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let isLow = item.state == .alert
        let share = min(max((item.number ?? 0) / max(item.end ?? 1, 0.0001), 0), 1)
        VStack(spacing: MemoraSpacing.xs) {
          ZStack(alignment: .bottom) {
            Rectangle().fill(ink.weak)
            Rectangle()
              .fill(isLow ? ink.strong : ink.strong.opacity(0.45))
              .frame(height: max(4, 104 * CGFloat(share)))
              .summaryBar(index, isVertical: true)
          }
          .frame(height: 104)
          .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
          .overlay {
            if isLow {
              RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous).strokeBorder(ink.strong, lineWidth: 2)
            }
          }
          Text(item.label ?? "")
            .font(isLow ? MemoraTypography.metadata.weight(.semibold) : MemoraTypography.metadata)
            .foregroundStyle(ink.text)
          Text(isLow ? "あと\(item.amount ?? "")" : (item.amount ?? ""))
            .font(isLow ? MemoraTypography.metadata.weight(.semibold) : MemoraTypography.metadata)
            .monospacedDigit()
            .foregroundStyle(isLow ? ink.text : ink.sub)
        }
        .lineLimit(2)
        .multilineTextAlignment(.center)
      }
    }
  }

  // MARK: - 予定と実際

  private var plannedActual: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      ForEach(Array(view.groups.enumerated()), id: \.offset) { index, group in
        let planned = group.items.first { $0.label == "予定" }, actual = group.items.first { $0.label == "実際" }
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(group.name)
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(ink.text)
          if let planned { plannedBar("予定", item: planned, color: ink.weak, isNow: false, index: index) }
          if let actual { plannedBar("実際", item: actual, color: ink.strong, isNow: true, index: index + 1) }
        }
      }
    }
  }

  private func plannedBar(_ title: String, item: SummaryView.Item, color: Color, isNow: Bool, index: Int) -> some View {
    HStack(spacing: MemoraSpacing.sm) {
      Text(title)
        .font(MemoraTypography.metadata)
        .foregroundStyle(ink.sub)
        .frame(width: 34, alignment: .leading)
      SummaryShareBar(share: abs(item.number ?? 0) / largest, height: 14, color: color, index: index)
      Text(item.amount ?? "")
        .font(isNow ? MemoraTypography.metadata.weight(.semibold) : MemoraTypography.metadata)
        .monospacedDigit()
        .foregroundStyle(isNow ? ink.text : ink.sub)
        .frame(minWidth: 48, alignment: .trailing)
    }
  }

  // MARK: - 時間の帯

  private var timeBars: some View {
    let end = max(view.items.map { ($0.start ?? 0) + ($0.number ?? 0) }.max() ?? 1, 1)
    let longest = view.items.compactMap(\.number).max()
    return VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let isNow = item.state == .now || (item.number == longest && !view.items.contains { $0.state == .now })
        HStack(spacing: MemoraSpacing.sm) {
          Text(item.label ?? "")
            .font(isNow ? MemoraTypography.secondary.weight(.semibold) : MemoraTypography.secondary)
            .foregroundStyle(ink.text)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .frame(width: 92, alignment: .leading)
          GeometryReader { geometry in
            let unit = geometry.size.width / CGFloat(end)
            RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous)
              .fill(isNow ? ink.strong : ink.weak)
              .frame(width: max(6, unit * CGFloat(item.number ?? 0)), height: 26)
              .summaryBar(index)
              .offset(x: unit * CGFloat(item.start ?? 0))
          }
          .frame(height: 26)
          Text("\(SummaryViewValidator.figure(item.number ?? 0))分")
            .font(isNow ? MemoraTypography.metadata.weight(.semibold) : MemoraTypography.metadata)
            .monospacedDigit()
            .foregroundStyle(isNow ? ink.text : ink.sub)
            .frame(width: 44, alignment: .trailing)
        }
      }
    }
  }
}
