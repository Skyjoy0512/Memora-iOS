# Liquid Glass タブの比較用アプリ

参照元は [sunniekapar/tabs の 51fb191](https://github.com/sunniekapar/tabs/tree/51fb1913338cd4fd8e7e07e6d2906826b47aa71d)。
`Upstream/` に当該コミットの `Tabs.swift`、`TabsBar.swift`、MITライセンスを無変更で収録。比較用の画面と操作結果の表示は `ReferenceApp.swift` にある。

## 実行

Xcode 27.2以降とiOSシミュレーターを使用する。外部開発ボリューム上の未作成ディレクトリを出力先に指定する。

```bash
reference_output=/Volumes/WorkspaceSSD/Development/Agents/Codex/memora-tabs-baseline
tools/reference/liquid-glass-tabs/build.sh "$reference_output"
xcrun simctl install <simulator-udid> "$reference_output/DerivedData/Build/Products/Debug-iphonesimulator/TabsReference.app"
xcrun simctl launch <simulator-udid> app.memora.development.tabs-reference
```

`build.sh` は出力先で独立したシミュレーター専用Xcodeプロジェクトを生成する。Bitrigが未登録のプロジェクトを対象外と判断したときは、スタンドアロンのビルドに切り替える。
Memoraの `Project.json` はこのディレクトリをコンパイル、リンク、バンドルの対象に含めない。比較用プロジェクトもReleaseのソース一覧から上流の2ファイルを除外し、起動コードはDebugのiOSシミュレーターに限定している。

## 上流の実装とMemoraへの適用

| 領域 | 上流 | Memoraでの判断 |
| --- | --- | --- |
| タブ定義とライフサイクル | `Tabs.Root` が `Tabs.Tab` の値、画像、コンテンツ、メニューを収集。`UITabBarController` が非表示のタブバーを持ち、個別の `UIHostingController` を初回選択で生成して保持する。非表示中の更新は次回表示まで保留する。 | 既存のSwiftUI `TabView` とNavigationStackを維持する。タブコンテンツをホストし直すと、共有コンポーザーや処理中のタスクのライフサイクルを再評価する必要がある。 |
| Safe Areaと重ね順 | 操作部は独立したホストに置き、通過タッチをコンテンツへ戻す。実測したバー高を `additionalSafeAreaInsets` に設定し、`UIScrollEdgeElementContainerInteraction` を表示中のスクロールビューに結び付ける。 | 既存フッターを唯一の高さ計測点とする。独立した安全領域調整を追加すると、コンポーザーや再生コントロールの余白が重複する。 |
| レンズとアイコン | 空の `UISegmentedControl` の標準レンズを使用。内部ビューと表示中のレイヤーから実際の形状を読み、塗りとアウトラインを境界でクリップする。持ち上げ中は対象アイコンがレンズと移動する。 | 公開Liquid Glass APIでレンズを描き、制御できる位置と形状をアイコンの描画にも利用する。上流と同じ屈折やクリッピングの境界を公開APIから取得することはできない。 |
| タッチとメニュー | 一つのタッチを追跡し、150msでホールド、500msでメニュー。10ptの移動で静止判定を更新する。バーへ戻って隣の中点を12pt越えるとドラッグへ復帰する。メニューは非表示で準備し、行の矩形と指の位置を照合してリリースで確定する。 | 時間、距離、単一指の連続性を参照する。座標変換の差し替えや内部のセグメント操作は引き継がず、確定したタブと途中のレンズ位置を分けて扱う。 |
| フレーム更新 | `UIUpdateLink` は80–120Hzを要求し、動きが止まった状態が11フレーム続くと停止する。 | フレームポーリングと `CATransaction.flush()` を引き継がず、指の入力とネイティブアニメーションで更新する。 |
| アクセシビリティ | UIKitセグメントのラベルと選択状態、カスタムアクション、メニュー行を公開する。上流READMEではVoiceOverによる行の選択後にメニューが残る場合を既知事項としている。 | 安定したタブ識別子と選択トレイトを維持し、カスタムアクションとメニュー行から同じ処理を起動する。 |

## 比較基準と確認結果

- `demo.gif` の283フレームと `demo.mp4` の約11.3秒を読み込み、0.5秒間隔で比較した。静止中のグレーのピル、移動中に伸縮するレンズ、アイコンのクリッピング、約7.5秒で開始する持ち上げとメニュー表示を確認した。 [上流GIF](https://github.com/sunniekapar/tabs/blob/51fb1913338cd4fd8e7e07e6d2906826b47aa71d/demo.gif) [上流MP4](https://github.com/sunniekapar/tabs/blob/51fb1913338cd4fd8e7e07e6d2906826b47aa71d/demo.mp4)
- iOS 27.2のiPhone 18 Pro Maxシミュレーターで、Ask AI・ジャーナルへのタップ、ライブラリへのドラッグ、ライブラリの長押しと外側タップによるキャンセルを確認した。続けて650msのホールド、500msの移動、250msの保持から指を離し、「ファイルを追加」が比較用アプリに一度表示されたことを確認した。
- 静止時は66 × 40pt、中心間隔は82pt、アイコンは19pt。メニュー表示時はレンズが34pt上がり1.15倍に拡大する。画面全体の暗転は20%。比較用アプリの実際の `Info.plist` で `CADisableMinimumFrameDurationOnPhone=true` を確認した。実機の描画、ハプティクス、120Hzの持続動作は未計測。
