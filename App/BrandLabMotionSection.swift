#if DEBUG
import SwiftUI

/// Summarises the reviewed motion timing without adding an animation to the
/// app. The existing four-candidate thinking screen remains the only place a
/// motion candidate can be played; production stays on the static symbol.
struct BrandLabMotionSection: View {
  private let trackWidth: CGFloat = 112
  private let longestBrandDuration = 1880.0

  var body: some View {
    BrandLabSection(number: "05", title: "モーション", status: "比較候補") {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Text("""
        ブランドの4シーンは時間と意味だけを比較します。ラボでは再生せず、\
        既存の4候補（A–D）は別画面で確認できます。保存・AI・録音の状態は動きに依存させません。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)

        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text(BrandLabCatalog.motionNote)
            .font(MemoraTypography.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

          ForEach(BrandLabCatalog.brandMotion) { candidate in
            motionRow(candidate, maximum: longestBrandDuration)
            if candidate.id != BrandLabCatalog.brandMotion.last?.id {
              Divider()
            }
          }
        }
        .padding(MemoraSpacing.lg)
        .memoraCard(fill: MemoraPalette.elevated)

        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text("機能操作の時間")
            .font(.headline)
          ForEach(BrandLabCatalog.functionalMotion) { candidate in
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
              Text(candidate.name)
                .font(.subheadline)
              Spacer(minLength: MemoraSpacing.sm)
              Text(candidate.note)
                .font(MemoraTypography.caption)
                .foregroundStyle(.secondary)
              Text("\(candidate.milliseconds)ms")
                .font(.caption.monospacedDigit())
                .foregroundStyle(candidate.milliseconds == 0 ? .secondary : .primary)
                .frame(minWidth: 52, alignment: .trailing)
            }
            .accessibilityElement(children: .combine)
          }
          Text("本文の到着・重複・中断は即時。保存確定後の行追加だけ220msの候補です。")
            .font(MemoraTypography.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(MemoraSpacing.lg)
        .memoraCard()

        NavigationLink {
          MemoraThinkingMotionExampleView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text("既存の4候補を開く")
                .font(.headline)
              Text("静止・Formation・Resonance・Continuity・Subtle Pulse")
                .font(MemoraTypography.metadata)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: MemoraSpacing.md)
            Image(icon: .chevronRight)
              .font(.footnote)
              .foregroundStyle(.tertiary)
          }
          .padding(MemoraSpacing.lg)
          .memoraCard()
        }
        .buttonStyle(.plain)
        .accessibilityHint("ブランドのモーション比較画面を開きます")

        Text("""
        ネイティブの描画負荷、割り込み、Reduce Motion、バッテリーは未検証です（GATE-04）。\
        採用前のため、Ask AIの待機表示は現行の静止のままです。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private func motionRow(_ candidate: BrandLabCatalog.MotionCandidate,
    maximum: Double) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(candidate.name)
          .font(.subheadline.weight(.semibold))
        Text(candidate.note)
          .font(MemoraTypography.caption)
          .foregroundStyle(.secondary)
        Spacer(minLength: MemoraSpacing.sm)
        Text("\(candidate.milliseconds)ms")
          .font(.caption.monospacedDigit())
      }
      ZStack(alignment: .leading) {
        Capsule()
          .fill(MemoraPalette.border)
          .frame(width: trackWidth, height: 6)
        Capsule()
          .fill(MemoraPalette.textSecondary)
          .frame(width: max(6, trackWidth * CGFloat(candidate.milliseconds) / CGFloat(maximum)), height: 6)
      }
      .accessibilityHidden(true)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(candidate.name)、\(candidate.milliseconds)ミリ秒、\(candidate.note)")
  }
}
#endif
