import SwiftUI

/// What teammates have shared with this person through CloudKit. Shared items
/// are snapshots the owner publishes, so they are shown here read-only and
/// update when the owner changes them.
struct TeamSharesView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    MemoraList {
      if let message = model.cloudSharing.availabilityMessage {
        Section {
          Label(message, icon: .icloudSlash)
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
      }

      if model.cloudSharing.receivedItems.isEmpty {
        MemoraEmptyState(
          illustration: .people,
          title: "共有されたものはありません",
          message: "チームのメンバーがフォルダやノートを共有すると、ここに表示されます。"
        )
      } else {
        ForEach(model.cloudSharing.receivedItems) { item in
          VStack(alignment: .leading, spacing: 4) {
            Label(item.title, icon: item.kind == "project" ? .folder : .docText)
              .font(.body.weight(.medium))
            Text(item.kind == "project" ? "フォルダ" : "記録")
              .font(MemoraTypography.metadata)
              .foregroundStyle(.secondary)
            SharedOwnerBadge(ownerName: item.ownerName)
              .padding(.top, MemoraSpacing.xxs)
          }
          .accessibilityElement(children: .combine)
          .accessibilityLabel("\(item.title)、\(item.kind == "project" ? "フォルダ" : "記録")、\(item.ownerName)さんが共有")
        }
      }
    }
    .navigationTitle("チームで共有されたもの")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .task {
      await model.cloudSharing.refreshAvailability()
      await model.cloudSharing.refreshReceived()
    }
    .onChange(of: scenePhase) { _, phase in
      guard phase == .active else { return }
      Task { await model.cloudSharing.refreshReceived() }
    }
  }
}
