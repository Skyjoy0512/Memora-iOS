#if DEBUG
import SwiftUI

/// A review-only comparison of the monochrome brand pack. Nothing on this
/// screen writes a preference or changes a production token; production already
/// uses the new monochrome identity.
struct BrandLabView: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.section) {
        BrandLabIntroduction()
        BrandLabSymbolSection()
        BrandLabIconSection()
        BrandLabPaletteSection()
        BrandLabTypeSection()
        BrandLabReviewSection()
        NavigationLink {
          BrandLabDecisionRegisterView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text("判断台帳（30項目）")
                .font(MemoraTypography.rowTitle)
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
        BrandLabStatusPill(text: "手描きブランド", emphasis: .neutral)
        BrandLabStatusPill(text: "本番反映", emphasis: .neutral)
        BrandLabStatusPill(text: "比較候補あり", emphasis: .candidate)
      }

      Text("適用済みの識別と読み物の基準を見る画面です")
        .font(MemoraTypography.editorialTitle)

      Text("""
      2026年12月25日、一筆で描く手描きのMemoraマークと iPhone標準の書体へ移行しました。\
      ブランドカラーは #000000 / #FFFFFF に限定し、Paperの暖色を無彩色のSemantic Colorへ置き換えています。\
      以前のロゴ・アイコンの比較は削除し、旧素材は本番バンドルに含めません。\
      録音UI・Live Activityの機能と状態色は変更していません。
      """)
      .font(MemoraTypography.metadata)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)

      HStack(spacing: MemoraSpacing.sm) {
        Label("モノトーンシンボル・無彩色パレットを採用", icon: .checkmarkCircle)
        Text("·")
        Label("新モーションは比較候補", icon: .circleDotted)
      }
      .font(MemoraTypography.metadata)
      .foregroundStyle(.tertiary)
    }
    .padding(MemoraSpacing.lg)
    .memoraCard()
  }
}
#endif
