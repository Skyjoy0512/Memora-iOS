import SwiftUI

struct WorkspaceSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var isCreatingTeam = false
  @State private var isJoiningTeam = false
  @State private var isPlanPresented = false
  @State private var showsReceivedShares = false
  @State private var showsSentNotice = false

  var body: some View {
    MemoraForm {
      WorkspaceSwitcher(onCreateTeam: { isCreatingTeam = true }, onJoinTeam: { isJoiningTeam = true })

      Section {
        Button {
          if model.hasTeamPlan {
            showsReceivedShares = true
          } else {
            isPlanPresented = true
          }
        } label: {
          MemoraMenuRowContent {
            HStack(spacing: MemoraSpacing.sm) {
              Text("届いた共有")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              Text(model.cloudSharing.receivedItems.isEmpty ? "なし" : "\(model.cloudSharing.receivedItems.count)件")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .memoraEnter()

        Button {
          showsSentNotice = true
        } label: {
          MemoraMenuRowContent {
            HStack(spacing: MemoraSpacing.sm) {
              Text("自分が共有したもの")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              Text("準備中")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .padding(.horizontal, MemoraSpacing.sm)
                .padding(.vertical, MemoraSpacing.xxs)
                .background(MemoraPalette.selection, in: Capsule())
                .fixedSize(horizontal: true, vertical: false)
            }
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("共有")
        }
      }
    }
    .navigationTitle("ワークスペースと共有")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .navigationDestination(isPresented: $showsReceivedShares) {
      TeamSharesView()
    }
    .sheet(isPresented: $isCreatingTeam) { TeamCreateSheet() }
    .sheet(isPresented: $isJoiningTeam) { TeamJoinSheet() }
    .sheet(isPresented: $isPlanPresented) { PaywallView() }
    .alert("自分が共有したもの", isPresented: $showsSentNotice) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("チームの共有はまだ接続されていません。共有したフォルダや記録は、ここに表示されます。")
    }
  }
}
