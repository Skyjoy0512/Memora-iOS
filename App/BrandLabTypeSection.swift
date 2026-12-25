#if DEBUG
import SwiftUI

/// Compares the maintained system-sans reading rhythm with the serif editorial
/// candidate. The pack ships no fonts, so the system serif is a visible stand-in
/// for Newsreader / Noto Serif JP; nothing is downloaded or embedded.
struct BrandLabTypeSection: View {
  @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 26
  @ScaledMetric(relativeTo: .title3) private var sectionSize: CGFloat = 19
  @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 17
  @ScaledMetric(relativeTo: .body) private var uiBodySize: CGFloat = 16
  @ScaledMetric(relativeTo: .body) private var sansLineGap: CGFloat = 9.5
  @ScaledMetric(relativeTo: .body) private var serifLineGap: CGFloat = 11
  @ScaledMetric(relativeTo: .footnote) private var metadataSize: CGFloat = 12

  var body: some View {
    BrandLabSection(number: "04", title: "タイポグラフィ", status: "一部採用", emphasis: .neutral) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Text("""
        操作・AI・議事録は system sans を維持し、ジャーナル本文だけ serif を採用しています。\
        サイズはCSS参考値をiOS ptで表示したもので、実装はDynamic Typeの意味づけを使います。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)

        typeCard(title: "機能本文 · System sans", status: "維持基準",
          detail: "17pt / 1.75。回答・議事録・操作の基準。",
          design: .default, lineGap: sansLineGap, isCandidate: false)

        typeCard(title: "ジャーナル本文 · Serif", status: "本番採用",
          detail: "17pt / 1.85。ジャーナルなど読ませる本文だけ。",
          design: .serif, lineGap: serifLineGap, isCandidate: true)

        hierarchyCard

        citationRow

        Text("""
        Newsreader / Noto Serif JP は未同梱です。iOSのsystem serifは代理で、\
        和文は環境のフォールバックに従います。実フォント、和英混植、ライセンスは GATE-03 で未確認です。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private func typeCard(title: String, status: String, detail: String,
    design: Font.Design, lineGap: CGFloat, isCandidate: Bool) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(title)
          .font(MemoraTypography.rowTitle)
        BrandLabStatusPill(text: status,
          emphasis: isCandidate ? .candidate : .neutral)
        Spacer(minLength: 0)
      }
      Text(detail)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
      Text(BrandLabCatalog.typeSampleText)
        .font(.system(size: bodySize, design: design))
        .lineSpacing(lineGap)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.top, MemoraSpacing.xs)
      Text("Form remembers form. Intelligence, accumulated.")
        .font(.system(size: bodySize, design: design))
        .lineSpacing(lineGap)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(MemoraSpacing.lg)
    .memoraCard(fill: MemoraPalette.elevated)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(title)。\(detail)。\(BrandLabCatalog.typeSampleText)")
  }

  private var hierarchyCard: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text("見出しの階層")
        .font(MemoraTypography.rowTitle)
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        Text("画面タイトル 26pt")
          .font(.system(size: titleSize, weight: .semibold))
        Text("セクション 19pt")
          .font(.system(size: sectionSize, weight: .semibold))
        Text("UI本文 16pt。操作と状態を短く伝えます。")
          .font(.system(size: uiBodySize))
        Text("メタデータ 12pt · 2026年12月6日")
          .font(.system(size: metadataSize))
          .foregroundStyle(.secondary)
      }
      Text("ブランド見出しと読み物だけserif候補。操作・AI・議事録はsansのままです。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(MemoraSpacing.lg)
    .memoraCard()
  }

  private var citationRow: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text("引用行（比較候補）")
        .font(MemoraTypography.rowTitle)
      HStack(spacing: MemoraSpacing.sm) {
        Text("【資料1】")
          .font(.subheadline.weight(.semibold))
        Text("プロジェクト会議 · 12:34")
          .font(.subheadline)
          .foregroundStyle(.secondary)
        Spacer(minLength: 0)
        Image(icon: .chevronRight, size: MemoraIconMetrics.accessory)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.tertiary)
      }
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
      Text("段落末尾の短い行として置く案。既存のinline引用と番号の対応は変えません。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(MemoraSpacing.lg)
    .memoraCard()
    .accessibilityElement(children: .combine)
    .accessibilityLabel("引用行の比較候補。資料1、プロジェクト会議、12時34分。操作はできません。")
  }
}
#endif
