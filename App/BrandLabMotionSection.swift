#if DEBUG
import SwiftUI

/// DEBUG-only comparison of the monochrome mark's motion candidates. Production
/// keeps the exact static symbol until a candidate is reviewed.
struct BrandLabMotionSection: View {
  @State private var selectedScene = MemoraBrandMonochromeMotion.Scene.origin
  private let longestBrandDuration = 1400.0

  var body: some View {
    BrandLabSection(number: "05", title: "モーション", status: "比較候補", emphasis: .candidate) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Text("""
        正円と2本の矩形という3要素を前提に、意味のある場面だけへ絞った候補です。\
        本番の初期評価では静止シンボルを優先し、保存・検索・生成の実状態に結びつく場合だけ使います。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)

        Picker("シーン", selection: $selectedScene) {
          ForEach(MemoraBrandMonochromeMotion.Scene.allCases) { scene in
            Text(scene.title).tag(scene)
          }
        }
        .pickerStyle(.segmented)

        MemoraBrandMonochromeMotion(scene: selectedScene, width: 180)
          .frame(maxWidth: .infinity)
          .padding(MemoraSpacing.lg)
          .memoraCard(fill: MemoraPalette.elevated)
          .id(selectedScene)

        Text(selectedScene.detail)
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
            if candidate.id != BrandLabCatalog.brandMotion.last?.id { Divider() }
          }
        }
        .padding(MemoraSpacing.lg)
        .memoraCard(fill: MemoraPalette.elevated)

        NavigationLink {
          MemoraThinkingMotionExampleView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text("待機表示の比較を開く")
                .font(.headline)
              Text("静止 / 静かなパルス")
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
          .foregroundStyle(.secondary)
      }
      GeometryReader { proxy in
        Capsule()
          .fill(MemoraPalette.textPrimary.opacity(0.16))
          .overlay(alignment: .leading) {
            Capsule()
              .fill(MemoraPalette.textPrimary)
              .frame(width: max(2, proxy.size.width * CGFloat(Double(candidate.milliseconds) / maximum)))
          }
      }
      .frame(height: 4)
      .accessibilityHidden(true)
    }
    .accessibilityElement(children: .combine)
  }
}
#endif
