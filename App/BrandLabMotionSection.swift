#if DEBUG
import SwiftUI

/// Native gallery study of the four reviewed motion scenes. The player is
/// DEBUG-only; production stays on the static adopted symbol.
struct BrandLabMotionSection: View {
  @State private var selectedSceneID = BrandMotionData.scenes[0].id
  private let trackWidth: CGFloat = 112
  private let longestBrandDuration = 1880.0

  private var selectedScene: BrandMotionScene {
    BrandMotionData.scenes.first { $0.id == selectedSceneID } ?? BrandMotionData.scenes[0]
  }

  var body: some View {
    BrandLabSection(number: "05", title: "モーション", status: "一部採用", emphasis: .neutral) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Text("""
        AssemblyはAsk AIの空状態、Retrievalは回答の引用行の強調で本番採用しています。\
        Synthesis／RecompositionはLabのギャラリーのみで、既存のA–Dは別画面で確認できます。\
        保存・AI・録音の状態は動きに依存させません。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)

        Text("ギャラリー再生")
          .font(.headline)
        Picker("シーン", selection: $selectedSceneID) {
          ForEach(BrandMotionData.scenes) { scene in
            Text(scene.title).tag(scene.id)
          }
        }
        .pickerStyle(.menu)
        MemoraBrandMotionPlayer(scene: selectedScene)
          .id(selectedScene.id)
        Text("""
        監査済みの96点輪郭とキーフレームを使ったギャラリー実装です。本番では空状態のAssemblyと\
        引用行のRetrievalだけを使い、AI進捗や保存状態には使いません。Reduce Motionでは強調を省きます。
        """)
        .font(MemoraTypography.caption)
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
              Text("モーション比較を開く")
                .font(.headline)
              Text("旧v1 A–C / 新シンボルD / 静止")
                .font(MemoraTypography.metadata)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: MemoraSpacing.md)
            Image(icon: .chevronRight, size: MemoraIconMetrics.accessory)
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
        採用後もAsk AIの待機表示は現行の静止のままです。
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
