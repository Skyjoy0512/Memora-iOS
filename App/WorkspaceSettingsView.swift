import SwiftUI

struct WorkspaceSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var isCreatingTeam = false
  @State private var isJoiningTeam = false
  @State private var isPlanPresented = false

  var body: some View {
    MemoraForm {
      WorkspaceSwitcher(onCreateTeam: { isCreatingTeam = true }, onJoinTeam: { isJoiningTeam = true })

      Section {
        if model.hasTeamPlan {
          NavigationLink {
            TeamSharesView()
          } label: {
            SettingsValue(
              title: "チーム共有",
              value: model.cloudSharing.receivedItems.isEmpty ? "なし" : "\(model.cloudSharing.receivedItems.count)件",
              icon: .person3Fill
            )
          }
        } else {
          Button {
            isPlanPresented = true
          } label: {
            SettingsValue(title: "チーム共有", value: "プラン条件あり・共有にはiCloud設定が必要", icon: .person3Fill)
          }
        }
      } header: {
        SettingsSectionTitle("共有")
      }
    }
    .memoraSettingsPage("ワークスペースと共有")
    .sheet(isPresented: $isCreatingTeam) { TeamCreateSheet() }
    .sheet(isPresented: $isJoiningTeam) { TeamJoinSheet() }
    .sheet(isPresented: $isPlanPresented) { PaywallView() }
  }
}
