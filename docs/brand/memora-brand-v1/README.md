# Memora — Brand assets v1.0

採用済み A2・P3 シンボルの実装用素材。既存プロジェクトは変更していません。

## すぐ使うファイル

| 用途 | ファイル |
|---|---|
| シンボル（透過） | `svg/memora-symbol-black.svg` / `-white.svg` |
| シンボル（外側余白込み） | `svg/memora-symbol-clearspace-black.svg` / `-white.svg` |
| LP / ナビゲーション | `svg/memora-horizontal-black.svg` / `-white.svg` |
| LP / ヒーロー | `svg/memora-stacked-black.svg` / `-white.svg` |
| 縦横ロゴ（余白込み） | `svg/memora-{horizontal,stacked}-clearspace-{black,white}.svg` |
| ワードマークのみ | `svg/memora-wordmark-black.svg` / `-white.svg` |
| iOS アイコン | `ios/AppIcon-light-1024.png` / `AppIcon-dark-1024.png` |
| Xcode用素材 | `ios/Assets.xcassets/`（既存カタログに必要なセットをマージ） |
| favicon | `web/favicon-light.svg` / `favicon-dark.svg` / `favicon.ico` |
| Webアイコン | `web/icon-{light,dark}-{16,32,48,192,512}.png` |
| 一覧 | `preview.png` |

SVGの文字はアウトライン化済み。フォントのインストール・外部読み込みは不要。すべて単色で拡大縮小可能。白版は暗い背景に配置する。

## ブランド・造形

- Name: Memora（ロゴ表記は小文字 `memora`）
- Brand message: Intelligence, accumulated. / 記憶は、知性になる。
- Design DNA: Form remembers form. / 形は、形を記憶する。
- Scientific × Artistic × Human
- 円弧と円は共通の半径を保持する。記憶された形が、新しい形へと継承される。
- シンボルは確定した形状を保持。ワードマークは暫定の Inter Medium、字間 −0.035em（カーニング自動調整なし）。

## 正規ジオメトリ

単位は任意（比率を固定）。原案: `M20 91V59A32 32 0 0 1 84 59V91` と `circle(128,59,32)`、線幅7、butt cap。配布SVGはその塗り輪郭に変換したもの。

| 項目 | 値 |
|---|---:|
| 共通半径 r | 32 |
| 垂直線 | 32 |
| 線幅 | 7 |
| 中心線間の最短距離 | 12 |
| 実際の輪郭間隔 | 5 |
| 外形（インク境界） | 147 × 71 |
| 最小クリアスペース（各辺） | 16 = 0.5r |
| 標準クリアスペース（各辺） | 32 = r |
| 広いクリアスペース（各辺） | 48以上 = 1.5r以上 |
| 縦横ロゴの内部間隔 | 24（暫定、インク境界基準） |
| アプリアイコン内の実際のシンボル幅 | 70% |

円の下端は開いた円弧の脚の下端より3.5下にある。採用原案を優先し、光学補正は勝手に加えていない。

色: #111111 / #FFFFFF。補助背景: #F5F4F0。SVGには背景を含めない（iOSアイコンとfaviconは背景あり）。

クリアスペースはロゴの実際の輪郭から測る。余白込み版は各辺32を含むため、通常版のCSS余白と重複させない。iOSアイコンは正方形・背景不透明、角丸はOSが処理するので焼き込まない。

## 実装

`guidelines/IMPLEMENTATION.md` を参照。開発エージェントにフォルダごと渡し、`guidelines/AGENT-PROMPT.md` を指示として使用できる。

## 検証・制約

- SVG XML構文検査済み。シンボルの元のストローク版とアウトライン版を4倍サイズでレンダリング比較済み（アンチエイリアス差あり）。
- 白黒、縦横ロゴ、アプリアイコン、16/24/32/64pxの実レンダリングを目視確認。16/24pxの70%占有アイコンは線が細く、32px以上を推奨。faviconは形状を維持しながら占有率88%に変更。16pxでは視認性に限界がある。
- iOS PNGは1024×1024 RGB不透明。実機、Xcodeビルド、ブラウザ全種での動作は未検証。Xcodeのダークアイコンは対応するSDK/iOSで使用する。
- 商標・既存ロゴ類似性は未調査。本番公開前に確認する。
- ワードマークの字形・光学的重心は暫定。本パックは正式シンボルの実装素材であって、商標クリアランスや完成済みのカスタム書体を保証しない。
- ワードマークの元書体 Inter のライセンスは同梱の `guidelines/Inter-license.txt` を参照。フォントファイル自体は同梱していない。
