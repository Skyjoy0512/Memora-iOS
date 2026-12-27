import SwiftUI

struct IntegrationsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var query = ""
  @State private var showsAdd = false
  @State private var refreshTick = 0

  var body: some View {
    let services = IntegrationCatalog.services.filter { service in
      service.id != "mcp" && (query.isEmpty || ([service.name, service.summary] + service.aliases + service.toolNames)
        .contains { $0.localizedStandardContains(query) })
    }
    let connected = services.filter { model.integrationHasConnection($0.id) }
    let connectable = services.filter { $0.isImplemented && !model.integrationHasConnection($0.id) }
    let upcoming = services.filter { !$0.isImplemented }

    MemoraForm {
      if !connected.isEmpty {
        Section {
          ForEach(connected) { service in
            connectedRow(service)
          }
        } header: {
          MemoraFormHeader {
            SettingsSectionTitle("つながっているもの")
          }
        }
      }

      if !connectable.isEmpty {
        Section {
          ForEach(connectable) { service in
            connectableRow(service)
          }
        } header: {
          MemoraFormHeader {
            SettingsSectionTitle("つなげるもの")
          }
        }
      }

      if !upcoming.isEmpty {
        Section {
          ForEach(upcoming) { service in
            upcomingRow(service)
          }
          plannedGoogleCalendarRow
        } header: {
          MemoraFormHeader {
            SettingsSectionTitle("これから")
          }
        }
      }

      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          IOSIntegrationSettingsView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .rectangleGrid2x2, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text("ショートカットとウィジェット")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .memoraEnter()

        MemoraMenuLink(dividerLeadingInset: 0) {
          WebhookSettingsView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .arrowUpRight, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text("ほかのサービスへ自動で送る")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .memoraEnter()
      }
    }
    .navigationTitle("連携サービス")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false, placement: .primaryAction) {
        ToolbarIconButton("連携を追加", icon: .plus) {
          showsAdd = true
        }
      }
    }
    .navigationDestination(isPresented: $showsAdd) {
      MCPServersView()
    }
    .searchable(text: $query, prompt: "サービスを検索")
    .onAppear { refreshTick += 1 }
  }

  private func connectedRow(_ service: IntegrationCatalog) -> some View {
    MemoraMenuLink {
      IntegrationDetailView(service: service)
    } label: {
      serviceLabel(service)
    }
    .accessibilityIdentifier("integration.row.\(service.id)")
    .memoraEnter()
  }

  private func connectableRow(_ service: IntegrationCatalog) -> some View {
    NavigationLink {
      IntegrationDetailView(service: service)
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.md) {
        serviceIcon(service)
        serviceText(service)
        Spacer(minLength: MemoraSpacing.sm)
        Text("つなぐ")
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: true, vertical: false)
      }
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .navigationLinkIndicatorVisibility(.hidden)
    .accessibilityIdentifier("integration.row.\(service.id)")
    .accessibilityValue(service.isImplemented ? status(service.id) : "未対応")
    .memoraEnter()
  }

  @ViewBuilder
  private func upcomingRow(_ service: IntegrationCatalog) -> some View {
    NavigationLink {
      IntegrationDetailView(service: service)
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.md) {
        serviceIcon(service)
        serviceText(service)
        Spacer(minLength: MemoraSpacing.sm)
        Text("準備中")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(.horizontal, MemoraSpacing.sm)
          .padding(.vertical, MemoraSpacing.xxs)
          .background(MemoraPalette.selection, in: Capsule())
          .fixedSize(horizontal: true, vertical: false)
      }
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .navigationLinkIndicatorVisibility(.hidden)
    .accessibilityIdentifier("integration.row.\(service.id)")
    .memoraEnter()
  }

  private var plannedGoogleCalendarRow: some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      googleCalendarTile
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text("Googleカレンダー")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text("Googleに直接つなぐ")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
      Spacer(minLength: MemoraSpacing.sm)
      Text("準備中")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.horizontal, MemoraSpacing.sm)
        .padding(.vertical, MemoraSpacing.xxs)
        .background(MemoraPalette.selection, in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }
    .frame(minHeight: MemoraSpacing.touchTarget)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Googleカレンダー、準備中")
    .memoraEnter()
  }

  private func serviceLabel(_ service: IntegrationCatalog) -> some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      serviceIcon(service)
      serviceText(service)
      Spacer(minLength: MemoraSpacing.sm)
    }
  }

  private func serviceIcon(_ service: IntegrationCatalog) -> some View {
    AIPluginIconView(icon: .resolve(pluginID: "service:" + service.id, name: service.name), size: 24)
      .frame(width: 44, height: 44)
      .background(MemoraPalette.selection,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
  }

  private var googleCalendarTile: some View {
    Image("CalendarGoogle")
      .resizable()
      .scaledToFit()
      .frame(width: 24, height: 24)
      .frame(width: 44, height: 44)
      .background(MemoraPalette.selection,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
      .accessibilityHidden(true)
  }

  private func serviceText(_ service: IntegrationCatalog) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(displayName(service))
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Text(displaySubtitle(service))
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
  }

  private func displayName(_ service: IntegrationCatalog) -> String {
    switch service.id {
    case "calendar": "カレンダー"
    default: service.name
    }
  }

  private func displaySubtitle(_ service: IntegrationCatalog) -> String {
    switch service.id {
    case "calendar": "予定を見る、確かめて追加する"
    case "gmail": "メールを探して読む。送りません"
    case "notion": "決めたページに文書を作る"
    case "github": "IssueとPull Requestを読む"
    case "linear": "課題と進み具合を読む"
    case "drive": "ファイルを探して読む"
    default: service.summary
    }
  }

  private func status(_ id: String) -> String {
    guard let service = IntegrationCatalog.services.first(where: { $0.id == id }) else { return "利用不可" }
    return model.integrationState(service).label
  }

}
