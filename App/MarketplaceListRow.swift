import SwiftUI

struct MarketplaceListRow: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.dynamicTypeSize) private var typeSize
  var item: MarketplaceItem
  var badge: String?
  var onConnectorDismiss: (() -> Void)?
  @State private var showsDetail = false
  @State private var isConnected = false

  var body: some View {
    HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: MemoraSpacing.md) {
      Button { showsDetail = true } label: {
        let layout = typeSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.md))
          : AnyLayout(HStackLayout(spacing: MemoraSpacing.lg))
        layout {
          MarketplaceItemIcon(item: item, size: 48)
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text(item.title).font(MemoraTypography.rowTitle)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
            if case .service(let service) = item {
              Text(service.connectionLabel(isConnected: isConnected))
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            if !isUnimplementedConnector {
              Text(badge ?? item.summary).font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            }
          }
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .contentShape(Rectangle())
      }
      // Some iOS 27 builds swallow the plain button's action inside this
      // scrolling row; the simultaneous tap keeps the row opening its detail.
      .simultaneousGesture(TapGesture().onEnded { showsDetail = true })
      .accessibilityIdentifier("marketplace.item.\(item.id)")

      if isInUse {
        Menu {
          Button("詳細を表示", icon: .infoCircle) { showsDetail = true }
          switch item {
          case .skill(let skill):
            Button("無効にする", icon: .minusCircle) { model.setSkillEnabled(skill.id, enabled: false) }
          case .template(let template):
            if !template.isCustom {
              Button("要約の選択肢から外す", icon: .minusCircle) { model.uninstallTemplate(template.id) }
            }
          case .service:
            Button("接続を管理", icon: .gearshape) { showsDetail = true }
          }
        } label: {
          Text("追加済み")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(item.title)の操作")
      } else if !isUnimplementedConnector {
        Button {
          switch item {
          case .template(let template): model.installTemplate(template.id)
          case .skill(let skill): model.setSkillEnabled(skill.id, enabled: true)
          case .service: showsDetail = true
          }
        } label: {
          Image(icon: .plus, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .background(MemoraPalette.selection, in: Circle())
            .contentShape(Circle())
        }
        .accessibilityLabel("\(item.title)を追加・接続")
      }
    }
    .buttonStyle(.plain)
    .foregroundStyle(MemoraPalette.textSecondary)
    .padding(.vertical, MemoraSpacing.sm)
    .fullScreenCover(isPresented: $showsDetail, onDismiss: refreshConnection) {
      MarketplaceDetailSheet(item: item)
    }
    .onAppear { updateConnection() }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { updateConnection() }
    }
  }

  private var isUnimplementedConnector: Bool {
    if case .service(let service) = item { return !service.isImplemented }
    return false
  }

  private var isInUse: Bool {
    switch item {
    case .skill(let skill): !model.disabledSkillIDs.contains(skill.id)
    case .template(let template): model.isTemplateAvailable(template.id)
    case .service: isConnected
    }
  }

  private func updateConnection() {
    if case .service(let service) = item {
      isConnected = model.integrationHasConnection(service.id)
    }
  }

  private func refreshConnection() {
    updateConnection()
    onConnectorDismiss?()
  }
}
