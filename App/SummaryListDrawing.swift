import SwiftUI

/// Pictures made of rows and boxes: an order, a comparison, what is there and
/// what is missing.
struct SummaryListDrawing: View {
  var view: SummaryView
  var ink: SummaryViewInk
  @State private var opened: Set<Int> = []
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    switch view.kind {
    case .comparison: comparison
    case .beforeAfter: beforeAfter
    case .prosCons: prosCons
    case .ingredients: ingredients
    case .dayFlow: dayFlow
    case .monthDates: SummaryMonthDrawing(view: view, ink: ink)
    case .steps, .priority: ordered
    case .checkedSpots: spots
    case .documents: documents
    case .makes: makes
    case .causeChain: causes
    case .flashcards: cards
    default: quotes
    }
  }

  // MARK: - 比べる

  private var comparison: some View {
    let groups = view.groups
    var labels: [String] = []
    for item in view.items where !labels.contains(item.label ?? "") { labels.append(item.label ?? "") }
    return Grid(horizontalSpacing: MemoraSpacing.xs, verticalSpacing: MemoraSpacing.xs) {
      GridRow {
        Text(verbatim: "")
          .gridCellUnsizedAxes([.horizontal, .vertical])
        ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
          Text(group.name)
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(ink.text)
            .frame(maxWidth: .infinity)
        }
      }
      ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
        GridRow {
          Text(label)
            .font(MemoraTypography.metadata)
            .foregroundStyle(ink.sub)
            .gridColumnAlignment(.leading)
          ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
            let item = group.items.first { ($0.label ?? "") == label }
            let isBest = item?.state == .now
            Text(item?.name ?? "")
              .font(MemoraTypography.secondary.weight(isBest ? .semibold : .regular))
              .monospacedDigit()
              .multilineTextAlignment(.center)
              .minimumScaleFactor(0.75)
              .padding(MemoraSpacing.sm)
              .frame(maxWidth: .infinity, minHeight: 44)
              .summaryTile(isBest ? .strong : .weak, ink: ink, radius: MemoraRadius.small)
              .summaryPart(index, isNow: isBest)
          }
        }
      }
    }
  }

  // MARK: - 前回と今回

  private var beforeAfter: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      ForEach(Array(view.groups.enumerated()), id: \.offset) { index, group in
        let before = group.items.first { $0.state == .before }, now = group.items.first { $0.state == .now }
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          if !group.name.isEmpty {
            Text(group.name)
              .font(MemoraTypography.metadata)
              .foregroundStyle(ink.sub)
          }
          HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
            box("前回", before?.name ?? "", isNow: false)
            box("今回", now?.name ?? "", isNow: true)
          }
        }
        .summaryPart(index)
      }
    }
  }

  private func box(_ title: String, _ text: String, isNow: Bool) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(title)
        .font(MemoraTypography.metadata)
        .opacity(0.75)
      Text(text)
        .summaryType(isNow ? .strong : .label, weight: .semibold)
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: isNow ? 72 : 60, alignment: .leading)
    .summaryTile(isNow ? .strong : .weak, ink: ink)
  }

  // MARK: - 良い点と困る点

  private var prosCons: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.sm) {
      ForEach(["良い", "困る"], id: \.self) { name in
        let items = view.items.filter { $0.group == name }
        if !items.isEmpty {
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text(name)
              .font(MemoraTypography.metadata)
              .opacity(0.75)
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
              Text(item.name)
                .font(MemoraTypography.secondary.weight(.medium))
            }
          }
          .fixedSize(horizontal: false, vertical: true)
          .padding(MemoraSpacing.md)
          .frame(maxWidth: .infinity, alignment: .topLeading)
          .summaryTile(name == "良い" ? .strong : .weak, ink: ink)
          .summaryPart(name == "良い" ? 0 : 1)
        }
      }
    }
  }

  // MARK: - 材料と量

  private var ingredients: some View {
    LazyVGrid(columns: [GridItem(.flexible(), spacing: MemoraSpacing.xl, alignment: .top), GridItem(.flexible(), alignment: .top)],
              spacing: 0) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        SummaryFigureRow(label: item.label ?? "", value: item.value ?? item.amount ?? "", ink: ink)
          .summaryPart(index)
      }
    }
  }

  // MARK: - 一日の流れ

  private var dayFlow: some View {
    VStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let stands = item.state == .alert
        HStack(spacing: MemoraSpacing.md) {
          Text(item.label ?? "")
            .font(MemoraTypography.metadata)
            .monospacedDigit()
            .foregroundStyle(ink.sub)
            .frame(width: 52, alignment: .leading)
          HStack(spacing: MemoraSpacing.sm) {
            Text(item.value ?? "")
              .font(MemoraTypography.secondary.weight(.medium))
              .frame(maxWidth: .infinity, alignment: .leading)
            if let note = item.note {
              Text(note)
                .font(MemoraTypography.metadata)
                .opacity(0.8)
            }
          }
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, MemoraSpacing.md)
          .padding(.vertical, MemoraSpacing.sm)
          .frame(maxWidth: .infinity, minHeight: 44)
          .summaryTile(stands ? .strong : .weak, ink: ink)
        }
        .summaryPart(index, isNow: stands)
      }
    }
  }

  // MARK: - 手順・先にやる順

  private var ordered: some View {
    VStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let stands = view.kind == .priority ? index == 0 : item.state == .alert
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
          Text("\(index + 1)")
            .font(MemoraTypography.secondary.weight(.semibold))
            .monospacedDigit()
            .opacity(0.8)
            .frame(minWidth: 18, alignment: .leading)
          Text(item.name)
            .font(view.kind == .priority && index == 0 ? MemoraTypography.rowTitle : MemoraTypography.secondary.weight(.medium))
            .frame(maxWidth: .infinity, alignment: .leading)
          if let note = item.note ?? (stands && view.kind == .steps ? "忘れやすい" : nil) {
            Text(note)
              .font(MemoraTypography.metadata)
              .opacity(0.8)
          }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.vertical, MemoraSpacing.md)
        .frame(maxWidth: .infinity, minHeight: view.kind == .priority && index == 0 ? 60 : 46)
        .summaryTile(stands ? .strong : .weak, ink: ink)
        .summaryPart(index, isNow: stands)
      }
    }
  }

  // MARK: - 見た所・そろった物

  private static let tiles = [GridItem(.adaptive(minimum: 104), spacing: MemoraSpacing.xs + MemoraSpacing.xxs, alignment: .top)]

  private var spots: some View {
    LazyVGrid(columns: Self.tiles, spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let look: SummaryTileLook = item.state == .alert ? .strong : (item.state == .notSeen ? .empty : .weak)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(item.label ?? "")
            .font(MemoraTypography.secondary.weight(.semibold))
          Text(item.note ?? (item.state == .alert ? "直す" : (item.state == .notSeen ? "見ていない" : "よし")))
            .font(MemoraTypography.metadata)
            .opacity(0.8)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(MemoraSpacing.sm + MemoraSpacing.xxs)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .summaryTile(look, ink: ink)
        .summaryPart(index, isNow: item.state == .alert)
      }
    }
  }

  private var documents: some View {
    LazyVGrid(columns: Self.tiles, spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let isReady = item.state == .done
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Group {
            if isReady {
              Image(icon: .checkmark, size: 18)
            } else {
              Text("まだ")
                .font(MemoraTypography.metadata)
            }
          }
          .frame(maxWidth: .infinity, minHeight: 20, alignment: .trailing)
          Text(item.label ?? "")
            .font(MemoraTypography.secondary.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(MemoraSpacing.sm + MemoraSpacing.xxs)
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .bottomLeading)
        .summaryTile(isReady ? .strong : .empty, ink: ink)
        .summaryPart(index)
      }
    }
  }

  // MARK: - もとと、できる物

  private var makes: some View {
    let from = view.items.filter { $0.state == .before }, to = view.items.filter { $0.state == .now }
    return HStack(spacing: MemoraSpacing.md) {
      VStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
        ForEach(Array(from.enumerated()), id: \.offset) { index, item in
          made(item.labelFirst, isNow: false).summaryPart(index)
        }
      }
      SummaryArrow(size: 24, color: ink.text)
        .summaryPart(from.count)
      VStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
        ForEach(Array(to.enumerated()), id: \.offset) { index, item in
          made(item.labelFirst, isNow: true).summaryPart(from.count + 1 + index, isNow: true)
        }
      }
    }
  }

  private func made(_ text: String, isNow: Bool) -> some View {
    Text(text)
      .font(isNow ? MemoraTypography.rowTitle : MemoraTypography.secondary.weight(.medium))
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      .padding(MemoraSpacing.sm)
      .frame(maxWidth: .infinity, minHeight: isNow ? 64 : 44)
      .summaryTile(isNow ? .strong : .weak, ink: ink)
  }

  // MARK: - なぜ起きたか

  private var causes: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let isRoot = index == view.items.count - 1
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          if index > 0 {
            Image(icon: .arrowDown, size: 16)
              .foregroundStyle(ink.sub)
              .padding(.leading, MemoraSpacing.lg)
          }
          HStack(spacing: MemoraSpacing.sm) {
            Text(item.labelFirst)
              .font(MemoraTypography.secondary.weight(.semibold))
              .frame(maxWidth: .infinity, alignment: .leading)
            if item.state == .open {
              Text("たぶん")
                .font(MemoraTypography.metadata)
                .opacity(0.8)
            }
          }
          .fixedSize(horizontal: false, vertical: true)
          .padding(MemoraSpacing.md)
          .frame(maxWidth: .infinity, minHeight: 48)
          .summaryTile(isRoot ? (item.state == .open ? .outline : .strong) : .weak, ink: ink)
        }
        .padding(.leading, stairs(index))
        .summaryPart(index, isNow: isRoot)
      }
    }
  }

  private func stairs(_ index: Int) -> CGFloat { CGFloat(min(index, 4)) * MemoraSpacing.lg }

  // MARK: - 覚えるカード

  private var cards: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: MemoraSpacing.sm, alignment: .top)], spacing: MemoraSpacing.sm) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let isOpen = opened.contains(index)
        Button {
          InteractionFeedback.shared.send(.selection)
          withAnimation(reduceMotion ? nil : MemoraMotion.control) {
            if isOpen { opened.remove(index) } else { opened.insert(index) }
          }
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text(isOpen ? (item.value ?? "") : (item.label ?? ""))
              .font(MemoraTypography.rowTitle)
            Spacer(minLength: 0)
            Text(isOpen ? "答え" : "押すと答え")
              .font(MemoraTypography.metadata)
              .opacity(0.75)
          }
          .multilineTextAlignment(.leading)
          .padding(MemoraSpacing.lg)
          .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
          .summaryTile(isOpen ? .strong : .weak, ink: ink, radius: MemoraRadius.source)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.label ?? "")
        .accessibilityValue(isOpen ? (item.value ?? "") : "答えは隠れています")
        .accessibilityHint("押すと答えの表示を切り替えます")
        .summaryPart(index)
      }
    }
  }

  // MARK: - 大きな言葉

  private var quotes: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("「\(item.value ?? "")」")
            .summaryType(index == 0 ? .answer : .strong, weight: .regular)
            .lineSpacing(MemoraTypography.readingLineSpacing)
            .foregroundStyle(ink.text)
          if let label = item.label {
            Text(label)
              .font(MemoraTypography.metadata)
              .foregroundStyle(ink.sub)
          }
        }
        .fixedSize(horizontal: false, vertical: true)
        .summaryPart(index)
      }
    }
  }
}

/// "直す時間　3日" with a hairline under it.
struct SummaryFigureRow: View {
  var label: String
  var value: String
  var ink: SummaryViewInk

  var body: some View {
    VStack(spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(label)
          .font(MemoraTypography.secondary)
          .foregroundStyle(ink.sub)
          .frame(maxWidth: .infinity, alignment: .leading)
        Text(value)
          .font(MemoraTypography.secondary.weight(.semibold))
          .monospacedDigit()
          .foregroundStyle(ink.text)
      }
      .fixedSize(horizontal: false, vertical: true)
      .padding(.vertical, MemoraSpacing.sm + MemoraSpacing.xxs)
      Rectangle()
        .fill(MemoraPalette.border)
        .frame(height: 1)
    }
    .accessibilityElement(children: .combine)
  }
}

/// The month the days fall in, or a short list when they span months.
private struct SummaryMonthDrawing: View {
  var view: SummaryView
  var ink: SummaryViewInk

  var body: some View {
    let days = view.items.compactMap { SummaryMonthGrid.parts($0.label ?? "") }
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      if days.count == view.items.count, let first = days.first, days.allSatisfy({ $0.year == first.year && $0.month == first.month }) {
        let marked = Set(days.map(\.day))
        let grid = SummaryMonthGrid.make(year: first.year, month: first.month)
        Text("\(first.month)月")
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(ink.text)
        Grid(horizontalSpacing: 0, verticalSpacing: MemoraSpacing.xs) {
          GridRow {
            ForEach(["日", "月", "火", "水", "木", "金", "土"], id: \.self) { name in
              Text(name)
                .summaryType(.tiny)
                .foregroundStyle(ink.sub)
                .frame(maxWidth: .infinity)
            }
          }
          ForEach(Array(grid.enumerated()), id: \.offset) { _, week in
            GridRow {
              ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                cell(day, isMarked: day.map(marked.contains) ?? false)
              }
            }
          }
        }
      }
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
            Text(SummaryViewText.shortDate(item.label ?? ""))
              .font(MemoraTypography.secondary.weight(.semibold))
              .monospacedDigit()
              .frame(minWidth: 72, alignment: .leading)
            Text(item.value ?? "")
              .font(MemoraTypography.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .foregroundStyle(ink.text)
          .summaryPart(index)
        }
      }
    }
  }

  private func cell(_ day: Int?, isMarked: Bool) -> some View {
    Text(day.map(String.init) ?? "")
      .summaryType(.small, weight: isMarked ? .semibold : .regular)
      .monospacedDigit()
      .foregroundStyle(isMarked ? ink.onStrong : ink.sub)
      .frame(width: 32, height: 28)
      .background {
        if isMarked {
          RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous).fill(ink.strong)
        }
      }
      .frame(maxWidth: .infinity)
  }
}
