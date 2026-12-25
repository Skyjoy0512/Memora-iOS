#if DEBUG
import SwiftUI

/// Read-only mirror of the thirty decisions in the v2.2 register. Filtering is
/// local view state; it is not saved and cannot mark an item as approved.
struct BrandLabDecisionRegisterView: View {
  @State private var filter = "すべて"

  private let categories = ["維持基準", "選択済み方向", "比較候補", "実験", "保留"]

  private var groups: [BrandLabDecisionGroup] {
    categories.compactMap { category in
      let decisions = BrandLabCatalog.decisions.filter { $0.category == category }
      guard !decisions.isEmpty else { return nil }
      return BrandLabDecisionGroup(category: category, decisions: decisions)
    }
  }

  private var visibleGroups: [BrandLabDecisionGroup] {
    filter == "すべて" ? groups : groups.filter { $0.category == filter }
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.section) {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text("""
          モノトーンブランドの判断台帳をそのまま読みます。区分は維持基準・選択済み方向・\
          比較候補・実験・保留の5つです。ここでの閲覧は承認ではありません。
          """)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)

          Text("""
          2026年12月20日、B02の新モノトーンシンボル、B03の光学サイズ、B04の60%コンパクトアイコン、\
          無彩色パレットを本番へ反映しました。旧v2.2の判断は比較履歴として残しています。
          """)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)

          HStack(spacing: MemoraSpacing.md) {
            Text("\(BrandLabCatalog.decisions.count)項目")
              .font(.subheadline.weight(.semibold))
            Spacer(minLength: MemoraSpacing.md)
            Picker("区分", selection: $filter) {
              Text("すべて").tag("すべて")
              ForEach(categories, id: \.self) { category in
                Text(category).tag(category)
              }
            }
            .pickerStyle(.menu)
            .accessibilityLabel("判断の区分")
          }
        }
        .padding(MemoraSpacing.lg)
        .memoraCard()

        ForEach(visibleGroups) { group in
          VStack(alignment: .leading, spacing: MemoraSpacing.md) {
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
              Text(group.category)
                .font(MemoraTypography.sectionHeading)
              BrandLabStatusPill(text: "\(group.decisions.count)件",
                emphasis: emphasis(for: group.category))
              Spacer(minLength: 0)
            }
            ForEach(group.decisions) { decision in
              decisionCard(decision)
            }
          }
        }

        Text("""
        G01: 反映したのは新モノトーンシンボル、回答横28ptコンパクト、60%アイコン、無彩色パレット、\
        モノトーンカバーです。ブランドモーション・録音UI・Live Activity・公開は保留のままです。\
        旧v2.2の台帳は docs/brand/memora-brand-v22/DECISIONS.md に履歴として残しています。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.vertical, MemoraSpacing.xxl)
      .frame(maxWidth: .infinity)
    }
    .background(MemoraPalette.background)
    .navigationTitle("判断台帳")
    .navigationBarTitleDisplayMode(.inline)
  }

  private func decisionCard(_ decision: BrandLabCatalog.Decision) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(decision.id)
          .font(MemoraTypography.metadata.monospaced().weight(.semibold))
          .padding(.horizontal, MemoraSpacing.sm)
          .padding(.vertical, MemoraSpacing.xxs + 1)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 6))
        Text(decision.target)
          .font(MemoraTypography.rowTitle)
        Spacer(minLength: 0)
        Text(decision.reference)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.tertiary)
      }

      Text(decision.policy)
        .font(MemoraTypography.secondary)
        .fixedSize(horizontal: false, vertical: true)

      Text(decision.boundary)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(MemoraSpacing.lg)
    .memoraCard(fill: MemoraPalette.elevated)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("""
    \(decision.id)、\(decision.category)、\(decision.target)。\(decision.policy)\
    \(decision.boundary)。参照 \(decision.reference)。
    """)
    .accessibilityIdentifier("brand.lab.decision.\(decision.id)")
  }

  private func emphasis(for category: String) -> BrandLabStatusPill.Emphasis {
    switch category {
    case "比較候補", "実験": .candidate
    case "保留": .held
    default: .neutral
    }
  }
}

private struct BrandLabDecisionGroup: Identifiable {
  var id: String { category }
  var category: String
  var decisions: [BrandLabCatalog.Decision]
}
#endif
