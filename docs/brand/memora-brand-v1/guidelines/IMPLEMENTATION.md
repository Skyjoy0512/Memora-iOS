# Implementation — iOS / LP

## iOS (SwiftUI)

既存の Assets.xcassets を置き換えず、`MemoraSymbolBlack.imageset`、`MemoraSymbolWhite.imageset` を追加する。AppIcon.appiconset は既存の設定と必要なサイズを確認してからマージする。iOS 18以降のダーク用画像も用意しているが、対応SDKでビルド確認すること。

```swift
struct MemoraSymbol: View {
    @Environment(\.colorScheme) private var scheme
    var width: CGFloat = 48
    var body: some View {
        Image(scheme == .dark ? "MemoraSymbolWhite" : "MemoraSymbolBlack")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: width)
            .accessibilityLabel("Memora")
    }
}
```

シンボル幅wに対して標準の各辺余白は w × 32/147。最小余白は w × 16/147。アイコンと異なりシンボルを正方形に引き伸ばさない。小さなタブバーでは実機で確認し、必要なら表示幅を確保する。既存ロゴ・機能・画面構成は不要に変更しない。

## LP / Web

`svg/` と `web/` の必要なファイルを public/brand/ にコピー（パスはプロジェクトに合わせて調整）。ナビゲーションには横組み、ヒーローには縦組みかシンボル単体を使う。タグラインはHTMLのテキストとして配置する。

```html
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="/brand/memora-horizontal-white.svg">
  <img src="/brand/memora-horizontal-black.svg" alt="Memora" class="brand-logo" width="361" height="71">
</picture>
<link rel="icon" href="/brand/favicon.ico" sizes="any">
<link rel="icon" href="/brand/favicon-light.svg" type="image/svg+xml">
<link rel="icon" href="/brand/favicon-dark.svg" type="image/svg+xml" media="(prefers-color-scheme: dark)">
```

```css
.brand-logo { display: block; width: 180px; max-width: 100%; height: auto; }
.brand-hero { background: #f5f4f0; color: #111111; }
```

サイト独自のテーマ切替を使用している場合、OSの色設定ではなく、その状態に応じてSVGを切り替える。横組みロゴ幅が180pxなら標準クリアスペースは約16px（180 × 32/361）。シンボル単体幅が48pxなら約10.5px。余白込み版を使う場合は余白の二重計上に注意。

禁止: 回転、縦横比変更、円と円弧の再配置、線幅変更、影・グラデーション、アイコンの角丸焼き込み。既存のLP本文・機能訴求はこの素材更新と切り分ける。
