#if DEBUG
import SwiftUI

/// Read-only list of the release review gates. Nothing here records a decision;
/// the screen exists so a review can be discussed without implying approval.
struct BrandLabReviewSection: View {
  var body: some View {
    BrandLabSection(number: "07", title: "確認ゲート", status: "未確認") {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Text("""
        新モノトーンシンボル、無彩色パレット、60%のコンパクトアイコンを本番へ反映しました。\
        実機、Liquid Glass、実フォント、描画性能、公開可否は未確認です。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)

        VStack(alignment: .leading, spacing: 0) {
          ForEach(BrandLabCatalog.reviewGates) { gate in
            gateRow(gate)
            if gate.id != BrandLabCatalog.reviewGates.last?.id {
              Divider()
            }
          }
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .memoraCard(fill: MemoraPalette.elevated)

        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Label("この画面自体は何も変更しません", icon: .lock)
            .font(.subheadline.weight(.semibold))
          Text("""
          保存・設定・配色・書体はこの画面から変更しません。適用ボタンもありません。\
          採否はレビューの後、人が明示的に決めます。
          """)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(MemoraSpacing.lg)
        .memoraCard()

        Text("""
        録音UIとLive Activityは現行維持（R01/R02）。実機レビューと公開は保留（G01）です。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private func gateRow(_ gate: BrandLabCatalog.ReviewGate) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(gate.id)
          .font(MemoraTypography.metadata.monospacedDigit().weight(.semibold))
          .foregroundStyle(.secondary)
        Text(gate.area)
          .font(.subheadline.weight(.semibold))
        Spacer(minLength: MemoraSpacing.sm)
        BrandLabStatusPill(text: "未確認", emphasis: .candidate)
      }
      Text(gate.check)
        .font(MemoraTypography.metadata)
        .fixedSize(horizontal: false, vertical: true)
      Text("判断 \(gate.decisions)")
        .font(MemoraTypography.metadata)
        .foregroundStyle(.tertiary)
    }
    .padding(.vertical, MemoraSpacing.md)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(gate.id)、\(gate.area)、\(gate.check)。判断 \(gate.decisions)。未確認。")
  }
}
#endif
