import SwiftUI

/// Something changed: a day, a choice, a count, a person.
struct SummaryChangeDrawing: View {
  var view: SummaryView
  var ink: SummaryViewInk
  var isCompact: Bool

  var body: some View {
    switch view.kind {
    case .dateMoved: dates
    case .picked: picked
    case .stillOpen: open
    case .countChanged: count
    case .split: split
    case .stopped: stopped
    case .returned: returned
    default: person
    }
  }

  // MARK: - 日が動いた

  private var dates: some View {
    HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        SummaryDateLeaf(item: item, topic: view.topic, isNow: item.state == .now, ink: ink, isCompact: isCompact)
          .summaryPart(index, isNow: item.state == .now)
      }
      Spacer(minLength: 0)
    }
  }

  // MARK: - 決まった

  private var picked: some View {
    let chosen = view.items.first { $0.state == .now }
    let rest = view.items.filter { $0.state != .now }
    return VStack(alignment: .leading, spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
      if let chosen {
        HStack(spacing: MemoraSpacing.sm) {
          Text(chosen.labelFirst)
            .summaryType(isCompact ? .strong : .answer, weight: .semibold)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
          Spacer(minLength: MemoraSpacing.xs)
          Image(icon: .checkmark, size: isCompact ? 18 : 22)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(maxWidth: .infinity, minHeight: isCompact ? 50 : 64, alignment: .leading)
        .summaryTile(.strong, ink: ink)
        .summaryPart(rest.count + 1, isNow: true)
      }
      if !rest.isEmpty {
        HStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
          ForEach(Array(rest.enumerated()), id: \.offset) { index, item in
            Text(item.labelFirst)
              .font(MemoraTypography.metadata)
              .summaryStruck()
              .lineLimit(2)
              .minimumScaleFactor(0.75)
              .multilineTextAlignment(.center)
              .padding(.horizontal, MemoraSpacing.sm)
              .frame(maxWidth: .infinity, minHeight: isCompact ? 32 : 40)
              .foregroundStyle(ink.sub)
              .summaryTile(.weak, ink: ink)
              .summaryPart(index)
          }
        }
      }
    }
  }

  // MARK: - まだ決まらない

  private var open: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        HStack(alignment: .center, spacing: MemoraSpacing.sm) {
          // An empty space where the answer will go.
          Color.clear
            .frame(maxWidth: isCompact ? 96 : 132)
            .frame(height: isCompact ? (view.items.count > 1 ? 34 : 56) : 56)
            .summaryTile(.empty, ink: ink)
          Text([item.unit, view.items.count > 1 || item.unit == nil ? item.labelFirst : nil].compactMap { $0 }.joined(separator: " "))
            .summaryType(isCompact ? .small : .strong, weight: .medium)
            .foregroundStyle(ink.text)
            .lineLimit(2)
          Spacer(minLength: 0)
        }
        .summaryPart(index)
      }
    }
  }

  // MARK: - 増えた・減った

  @ViewBuilder
  private var count: some View {
    if let before = view.items.first, let now = view.items.last, let old = before.number, let new = now.number {
      if ["人", "名"].contains(now.unit ?? ""), old >= 1, new >= 0, max(old, new) <= 10, old == old.rounded(), new == new.rounded() {
        faces(old: Int(old), new: Int(new), before: before, now: now)
      } else {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          bar(before, share: old / max(old, new, 1), isNow: false, index: 0)
          bar(now, share: new / max(old, new, 1), isNow: true, index: 1)
        }
      }
    }
  }

  private func faces(old: Int, new: Int, before: SummaryView.Item, now: SummaryView.Item) -> some View {
    let total = max(old, new)
    let size: CGFloat = isCompact ? 26 : 30
    return VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      LazyVGrid(columns: Array(repeating: GridItem(.fixed(size), spacing: MemoraSpacing.xs + MemoraSpacing.xxs), count: isCompact ? 5 : 10),
                alignment: .leading, spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
        ForEach(0..<total, id: \.self) { index in
          MemoraFaceView(face: MemoraFace.allCases[index % MemoraFace.allCases.count], size: size)
            .opacity(index < new ? 1 : 0.3)
            .summaryPart(index)
        }
      }
      .foregroundStyle(ink.text)
      Text("\(before.amount ?? "")から\(now.amount ?? "")")
        .font(MemoraTypography.metadata)
        .foregroundStyle(ink.sub)
    }
  }

  private func bar(_ item: SummaryView.Item, share: Double, isNow: Bool, index: Int) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.xs) {
        if let label = item.label {
          Text(label)
            .font(MemoraTypography.metadata)
            .foregroundStyle(ink.sub)
        }
        Text(item.amount ?? "")
          .summaryType(isNow ? .strong : .label, weight: isNow ? .semibold : .regular)
          .monospacedDigit()
          .foregroundStyle(isNow ? ink.text : ink.sub)
      }
      SummaryShareBar(share: share, height: isNow ? 16 : 12, color: isNow ? ink.strong : ink.weak, index: index)
    }
  }

  // MARK: - 分かれた

  private var split: some View {
    let rest = Array(view.items.dropFirst())
    return VStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
      if let first = view.items.first {
        Text(first.labelFirst)
          .summaryType(isCompact ? .small : .label, weight: .medium)
          .lineLimit(1)
          .minimumScaleFactor(0.75)
          .padding(.horizontal, MemoraSpacing.md)
          .frame(maxWidth: .infinity, minHeight: isCompact ? 32 : 44)
          .summaryTile(.weak, ink: ink)
          .summaryPart(0)
      }
      HStack(alignment: .top, spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
        ForEach(Array(rest.enumerated()), id: \.offset) { index, item in
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(item.labelFirst)
              .summaryType(isCompact ? .label : .strong, weight: .semibold)
            if let note = item.note ?? (item.label == nil ? nil : item.value) {
              Text(note)
                .font(MemoraTypography.metadata)
                .opacity(0.75)
            } else if item.state == .open {
              Text("まだ決めていない")
                .font(MemoraTypography.metadata)
                .opacity(0.75)
            }
          }
          .lineLimit(2)
          .minimumScaleFactor(0.75)
          .padding(MemoraSpacing.md)
          .frame(maxWidth: .infinity, minHeight: isCompact ? 52 : 72, alignment: .leading)
          .summaryTile(item.state == .now ? .strong : .outline, ink: ink)
          .summaryPart(index + 1, isNow: item.state == .now)
        }
      }
    }
  }

  // MARK: - やめた

  private var stopped: some View {
    Text(view.items.first?.labelFirst ?? "")
      .summaryType(isCompact ? .answer : .sentence, weight: .semibold)
      .summaryStruck()
      .lineLimit(2)
      .minimumScaleFactor(0.6)
      .multilineTextAlignment(.center)
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: isCompact ? 72 : 96)
      .summaryTile(.weak, ink: ink)
      .summaryPart(0)
  }

  // MARK: - 前に戻った

  private var returned: some View {
    HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
      ForEach(Array(view.items.enumerated()), id: \.offset) { index, item in
        let isNow = item.state == .now
        VStack(spacing: MemoraSpacing.xxs) {
          Text(item.labelFirst)
            .summaryType(isNow ? .strong : .label, weight: .semibold)
            .summaryStruck(item.state == .rejected)
          if isNow {
            Text("に戻す")
              .font(MemoraTypography.metadata)
          } else if let note = item.note {
            Text(note)
              .font(MemoraTypography.metadata)
              .opacity(0.75)
          }
        }
        .lineLimit(2)
        .minimumScaleFactor(0.7)
        .multilineTextAlignment(.center)
        .padding(.horizontal, MemoraSpacing.xs)
        .frame(maxWidth: isNow ? .infinity : (isCompact ? 60 : 84), minHeight: isNow ? (isCompact ? 80 : 104) : (isCompact ? 54 : 68))
        .summaryTile(isNow ? .strong : .weak, ink: ink)
        .summaryPart(index, isNow: isNow)
      }
    }
  }

  // MARK: - 人が変わった

  private var person: some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      if let before = view.items.first, let now = view.items.last {
        face(before.labelFirst, size: isCompact ? 38 : 52, isNow: false)
          .summaryPart(0)
        SummaryArrow(size: isCompact ? 20 : 24, color: ink.text)
          .summaryPart(1)
        face(now.labelFirst, size: isCompact ? 62 : 84, isNow: true)
          .summaryPart(2, isNow: true)
        Spacer(minLength: 0)
      }
    }
  }

  private func face(_ name: String, size: CGFloat, isNow: Bool) -> some View {
    VStack(spacing: MemoraSpacing.xs) {
      PersonAvatar(name: name, size: size)
        .opacity(isNow ? 1 : 0.4)
      Text(name)
        .font(isNow ? MemoraTypography.secondary.weight(.semibold) : MemoraTypography.metadata)
        .foregroundStyle(isNow ? ink.text : ink.sub)
        .lineLimit(1)
    }
  }
}

/// A page torn off a desk calendar. The day that no longer counts is struck.
struct SummaryDateLeaf: View {
  var item: SummaryView.Item
  var topic: String?
  var isNow: Bool
  var ink: SummaryViewInk
  var isCompact: Bool

  var body: some View {
    let day = SummaryDateParts(item.value ?? item.label ?? "")
    let width: CGFloat = isNow ? (isCompact ? 82 : 116) : (isCompact ? 54 : 72)
    let height: CGFloat = isNow ? (isCompact ? 88 : 118) : (isCompact ? 60 : 78)
    VStack(spacing: 0) {
      Text(isNow ? (topic ?? day.month ?? "今") : (day.month ?? item.label ?? "前"))
        .summaryType(isNow ? .small : .tiny, weight: .semibold)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, MemoraSpacing.xs)
        .frame(maxWidth: .infinity, minHeight: isNow ? 26 : 20)
      Rectangle()
        .fill(isNow ? ink.onStrong : ink.onWeak)
        .opacity(0.3)
        .frame(height: 1)
      Text(isNow && day.month != nil && topic != nil ? day.short : day.day)
        .summaryType(isNow ? (isCompact ? .answer : .sentence) : (isCompact ? .strong : .answer), weight: .semibold)
        .monospacedDigit()
        .summaryStruck(!isNow)
        .lineLimit(2)
        .minimumScaleFactor(0.5)
        .multilineTextAlignment(.center)
        .padding(.horizontal, MemoraSpacing.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(width: width, height: height)
    .summaryTile(isNow ? .strong : .weak, ink: ink)
  }
}

/// An arrow to the right, in the same pen as the app's other icons.
struct SummaryArrow: View {
  var size: CGFloat
  var color: Color

  var body: some View {
    Image(icon: .arrowDown, size: size)
      .rotationEffect(.degrees(-90))
      .foregroundStyle(color)
      .accessibilityHidden(true)
  }
}

/// A bar whose length is a share of the width it is given.
struct SummaryShareBar: View {
  var share: Double
  var height: CGFloat
  var color: Color
  var index: Int

  var body: some View {
    GeometryReader { geometry in
      Capsule()
        .fill(color)
        .frame(width: max(height, geometry.size.width * min(max(share, 0), 1)), height: height)
        .summaryBar(index)
    }
    .frame(height: height)
  }
}
