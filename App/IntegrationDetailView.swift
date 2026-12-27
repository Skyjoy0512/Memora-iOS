import SwiftUI

struct IntegrationDetailView: View {
  @Environment(MemoraModel.self) private var model
  var service: IntegrationCatalog
  var isMarketplaceSheet = false
  @State private var permissionFailure = false
  @State private var connected = false
  @State private var showsConnectMoment = false
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    let state = model.pluginCatalog().first { $0.id == "service:" + service.id }?.state ?? model.integrationState(service)
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.section) {
        header

        if !service.isImplemented {
          Text(service.summary)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .memoraEnter()
        } else {
          capabilitiesSection
          notAllowedSection
          askAICard
          Text(permissionNote)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .memoraEnter()
        }
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.xl)
      .padding(.bottom, MemoraSpacing.section)
      .frame(maxWidth: .infinity, alignment: .center)
    }
    .onAppear { connected = model.integrationHasConnection(service.id) }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { connected = model.integrationHasConnection(service.id) }
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if service.isImplemented {
        MarketplaceDetailFooter {
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            if let reason = state.reason {
              Text(reason)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("connector.requirement")
            }
            connectionAction(ready: connected)
          }
        }
      }
    }
    .background(MemoraPalette.background)
    .tint(MemoraPalette.textPrimary)
    .navigationTitle("")
    .navigationBarTitleDisplayMode(.inline)
    .navigationBarBackButtonHidden(isMarketplaceSheet)
    .memoraBackButton(!isMarketplaceSheet)
    .memoraScreenEntrance()
    .serviceConnectMoment(isPresented: $showsConnectMoment, serviceID: service.id, serviceName: service.name)
    .toolbar {
      ToolbarMenuActionItem {
        Menu {
          ShareLink(item: "\(service.name)\n\(service.summary)") {
            Label("連携を共有", icon: .squareAndArrowUp)
          }
        } label: {
          ToolbarActionLabel("その他", icon: .ellipsis)
        }
        .accessibilityLabel("その他")
      }
    }
    .alert("アクセスを許可できませんでした", isPresented: $permissionFailure) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("設定アプリでカレンダーへのアクセスを確認してください。")
    }
  }

  private var header: some View {
    HStack(alignment: .center, spacing: MemoraSpacing.xl) {
      AIPluginIconView(icon: .resolve(pluginID: "service:" + service.id, name: service.name), size: 44)
        .frame(width: 80, height: 80)
        .background(MemoraPalette.selection,
                    in: RoundedRectangle(cornerRadius: MemoraSpacing.xl + MemoraSpacing.xxs, style: .continuous))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(service.name)
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
          .memoraTitleReveal()
          .accessibilityAddTraits(.isHeader)
        Text(statusSubtitle)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      Spacer(minLength: 0)
    }
    .memoraEnter()
  }

  private var statusSubtitle: String {
    if !service.isImplemented { return "準備中" }
    return connected ? "つながっています" : "まだつながっていません"
  }

  private var capabilitiesSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      SettingsSectionTitle("できること")
      VStack(spacing: 0) {
        ForEach(Array(service.capabilities.enumerated()), id: \.offset) { index, capability in
          HStack(alignment: .center, spacing: MemoraSpacing.md) {
            Image(icon: capabilityIcon(index), size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text(capability)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.vertical, MemoraSpacing.md)
          .frame(minHeight: 52)
          if index < service.capabilities.count - 1 {
            MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
          }
        }
      }
      .memoraCard()
    }
    .memoraEnter()
  }

  private func capabilityIcon(_ index: Int) -> MemoraIcon {
    switch service.id {
    case "gmail": index == 0 ? .magnifyingglass : .envelopeOpen
    case "calendar": index == 0 ? .calendar : .plus
    case "notion": .docText
    case "github", "linear": .checklist
    case "mcp": .plugsConnected
    default: .checkmark
    }
  }

  private var notAllowedSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      SettingsSectionTitle("しないこと")
      VStack(spacing: 0) {
        ForEach(Array(notAllowed.enumerated()), id: \.offset) { index, line in
          HStack(alignment: .center, spacing: MemoraSpacing.md) {
            Image(icon: .xmark, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text(line)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.vertical, MemoraSpacing.md)
          .frame(minHeight: 52)
          if index < notAllowed.count - 1 {
            MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
          }
        }
      }
      .memoraCard()
    }
    .memoraEnter()
  }

  private var notAllowed: [String] {
    switch service.id {
    case "gmail": ["メールを送る、消す、書きかえる"]
    case "github", "linear": ["IssueやPull Requestを書きかえる"]
    case "notion": ["ページを検索・閲覧する"]
    case "calendar": ["確認せずに予定を追加する"]
    default: ["読み取り以外の操作"]
    }
  }

  private var askAICard: some View {
    let enabled = model.integrationIsEnabled(service.id)
    return Button {
      InteractionFeedback.shared.send(.selection)
      model.setIntegrationEnabled(service.id, enabled: !enabled)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Text("Ask AIで使う")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        Toggle("Ask AIで使う", isOn: .constant(enabled))
          .labelsHidden()
          .tint(MemoraPalette.action)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .frame(maxWidth: .infinity)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: 52)
    .memoraCard()
    .memoraEnter()
    .accessibilityRepresentation {
      Toggle("Ask AIで使う", isOn: Binding(
        get: { model.integrationIsEnabled(service.id) },
        set: { model.setIntegrationEnabled(service.id, enabled: $0) }))
        .labelsHidden()
    }
  }

  private var permissionNote: String {
    switch service.id {
    case "gmail":
      "読んだメールの内容は、「使うAI」で選んだAIに渡ります。つなぐのをやめると、すぐに読めなくなります。"
    default:
      service.permissions
    }
  }

  @ViewBuilder private func connectionAction(ready: Bool) -> some View {
    switch service.id {
    case "gmail":
      NavigationLink { GmailSettingsView() } label: { actionLabel(ready ? "接続を管理" : "Gmailにつなぐ") }
        .buttonStyle(.plain)
    case "notion":
      NavigationLink { NotionSettingsView() } label: { actionLabel(ready ? "接続を管理" : "Notionにつなぐ") }
        .buttonStyle(.plain)
    case "mcp":
      NavigationLink { MCPServersView() } label: { actionLabel("連携を追加・管理") }
        .buttonStyle(.plain)
    case "github", "linear":
      if let preset = MCPServerConfig.Preset(rawValue: service.id) {
        NavigationLink { MCPServiceSettingsView(preset: preset) } label: { actionLabel(ready ? "接続を管理" : "接続") }
          .buttonStyle(.plain)
      }
    case "calendar":
      if CalendarService.access != .granted {
        Button {
          Task {
            if !(await CalendarService.requestAccess()) { permissionFailure = true }
            let nowConnected = model.integrationHasConnection(service.id)
            if nowConnected, !connected { showsConnectMoment = true }
            connected = nowConnected
          }
        } label: { actionLabel("接続") }
        .buttonStyle(.plain)
      } else {
        MarketplaceDetailActionLabel(title: "接続済み", icon: .checkmark)
          .accessibilityLabel("カレンダーは接続済みです")
      }
    default:
      EmptyView()
    }
  }

  private func actionLabel(_ title: String) -> some View {
    MarketplaceDetailActionLabel(title: title)
  }

  private var accessLabel: String {
    switch service.id {
    case "gmail", "github", "linear": "読み取り専用"
    case "calendar": "予定の閲覧・追加"
    case "notion": "ページの作成"
    case "mcp": "接続先に準ずる"
    default: "準備中"
    }
  }
}
