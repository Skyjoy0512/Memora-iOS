import SwiftUI

struct SettingsNotesView: View {
  var body: some View {
    MemoraForm {
      Section {
        Text("同期とアカウントはまだ接続されていません。録音と整理は、このiPhoneの中で使えます。")
      } header: { MemoraFormHeader { SettingsSectionTitle("アカウント") } }
      Section {
        Text("プランはこのiPhoneの設定として保存します。アプリ内購入は準備中です。")
        Text("チームの作成には、サービスへの接続とチームプランまたは法人ライセンスが必要です。")
      } header: { MemoraFormHeader { SettingsSectionTitle("プラン") } }
      Section {
        Text("「表示と触覚」の明るさで「自動」「ライト」「ダーク」を選べます。")
      } header: { MemoraFormHeader { SettingsSectionTitle("表示") } }
      Section {
        Text("ライブラリの＋から録音や音声の取り込みを始められます。録音は端末に保存し、ライブラリから開けます。")
        Text("機種変更に備えて、容量とバックアップのバックアップから記録を書き出せます。")
      } header: { MemoraFormHeader { SettingsSectionTitle("録音と保存") } }
      Section {
        Text("アプリを開いたときと、5分以上離れたあとに戻ったときに解除を求めます。録音中はロックしません。")
      } header: { MemoraFormHeader { SettingsSectionTitle("Face IDでロック") } }
      Section {
        NavigationLink("データの保存先と外部送信") { PrivacyStorageView() }
      } header: { MemoraFormHeader { SettingsSectionTitle("データ") } }
    }
    .navigationTitle("ヘルプ")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
  }
}
