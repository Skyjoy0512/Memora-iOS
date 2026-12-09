#if DEBUG
import SwiftUI

/// A review-only comparison of the supplied Memora Brand Master v2.2 pack.
/// Nothing on this screen writes a preference or changes a production token;
/// the approved v1 identity stays live until the person approves a candidate.
struct BrandLabView: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.section) {
        BrandLabIntroduction()
        BrandLabSymbolSection()
        BrandLabIconSection()
        BrandLabPaletteSection()
        BrandLabTypeSection()
        BrandLabMotionSection()
        BrandLabArtworkSection()
        BrandLabReviewSection()
        NavigationLink {
          BrandLabDecisionRegisterView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text("判断台帳（30項目）")
                .font(.headline)
              Text("維持基準・選択済み方向・比較候補・実験・保留")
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
        .accessibilityHint("設計判断をID別に読みます")
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.vertical, MemoraSpacing.xxl)
      .frame(maxWidth: .infinity)
    }
    .background(MemoraPalette.background)
    .navigationTitle("ブランド・デザインラボ")
    .navigationBarTitleDisplayMode(.inline)
  }
}

private struct BrandLabIntroduction: View {
  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      HStack(spacing: MemoraSpacing.sm) {
        BrandLabStatusPill(text: "v2.2", emphasis: .neutral)
        BrandLabStatusPill(text: "一部本番採用", emphasis: .neutral)
        BrandLabStatusPill(text: "比較候補あり", emphasis: .candidate)
      }

      Text("候補を見るための画面です")
        .font(.title2.weight(.semibold))

      Text("""
      2026年12月6日、Playful Assembly、回答横26pt、実輪郭66%のアプリアイコン、Paperパレット、\
      ジャーナル本文のserifを本番へ反映しました。ブランドモーションのAssemblyとRetrievalを本番採用、\
      録音UI・Live Activityは変更していません。記録の読み込み、保存、外部通信は行いません。
      """)
      .font(MemoraTypography.metadata)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)

      HStack(spacing: MemoraSpacing.sm) {
        Label("シンボル・Paper・ジャーナルserifは採用", icon: .checkmarkCircle)
        Text("·")
        Label("Assembly・Retrievalを採用", icon: .circleDotted)
      }
      .font(MemoraTypography.caption)
      .foregroundStyle(.tertiary)
    }
    .padding(MemoraSpacing.lg)
    .memoraCard()
  }
}
#endif
