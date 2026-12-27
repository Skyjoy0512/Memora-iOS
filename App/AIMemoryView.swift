import SwiftUI

/// What Ask AI remembers and the skills and scheduled requests it may use.
struct AIMemoryView: View {
  @Environment(MemoraModel.self) private var model
  @State private var editing: AIMemory?
  @State private var showsAllMemories = false

  var body: some View {
    @Bindable var model = model
    let memories = model.visibleAIMemories
    let topMemories = Array(memories.prefix(2))
    let skills = Array(model.skillCatalog.prefix(2))
    let agents = Array(model.residentAgents.prefix(2))

    MemoraForm {
      Section {
        Toggle(isOn: $model.isAIMemoryEnabled) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("記憶を使う")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("覚えたことを、回答に生かします")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
        }
        .tint(MemoraPalette.action)
        .accessibilityHint("オンのとき、Ask AIは覚えた内容と、関係しそうな過去の会話を参考に答えます。「〇〇を覚えておいて」と頼むと追加されます。")
        .memoraEnter()
      }

      Section {
        if memories.isEmpty {
          MemoraEmptyState(illustration: .notebook, title: "まだ何も覚えていません")
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        } else {
          ForEach(topMemories) { memory in
            memoryRow(memory)
          }
        }
      } header: {
        MemoraFormHeader {
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            SettingsSectionTitle("覚えていること")
            Spacer(minLength: MemoraSpacing.sm)
            Text("\(memories.count)件")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
            if !memories.isEmpty {
              Button("すべて") {
                showsAllMemories = true
              }
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(minHeight: MemoraSpacing.touchTarget)
            }
          }
        }
      }

      Section {
        ForEach(skills) { skill in
          skillRow(skill)
        }
        MemoraMenuLink(dividerLeadingInset: 0) {
          SkillsView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .plus, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text("スキルを追加")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
        }
        .accessibilityIdentifier("settings.memory.addSkill")
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("スキル")
        }
      }

      Section {
        ForEach(agents) { agent in
          agentRow(agent)
        }
        MemoraMenuLink(dividerLeadingInset: 0) {
          ResidentAgentsView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .plus, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text("依頼を追加")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
        }
        .accessibilityIdentifier("settings.memory.addResident")
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("決まった時間の依頼")
        }
      } footer: {
        Text("質問に合うものだけを、選んだAIに送ります。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .navigationTitle("Ask AIの記憶とスキル")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .sheet(item: $editing) { memory in
      AIMemoryEditor(memory: memory)
    }
    .sheet(isPresented: $showsAllMemories) {
      NavigationStack {
        AIMemoryListView()
      }
    }
    .onChange(of: model.currentTeamID) {
      editing = nil
      showsAllMemories = false
    }
  }

  private func memoryRow(_ memory: AIMemory) -> some View {
    Button {
      editing = memory
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.sm) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(memory.text)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
          Text(kindLabel(memory))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
        Spacer(minLength: MemoraSpacing.sm)
        if let badge = reviewBadge(memory) {
          Text(badge)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textPrimary)
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.xxs)
            .background(MemoraPalette.selection, in: Capsule())
            .fixedSize(horizontal: true, vertical: false)
        }
        MemoraDisclosureArrow()
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityHint("タップして編集")
    .memoraEnter()
  }

  private func kindLabel(_ memory: AIMemory) -> String {
    switch memory.semantic?.type ?? .fact {
    case .fact: "事実"
    case .style: "文章の好み"
    case .role: "役割"
    case .constraint: "作業上の制約"
    case .project: "続いている仕事"
    }
  }

  private func reviewBadge(_ memory: AIMemory) -> String? {
    switch memory.status {
    case .current: nil
    case .updateCandidate, .unconfirmed: "見直し"
    case .conflicted: "矛盾あり"
    case .historical: "過去"
    case .disabled: "無効"
    }
  }

  private func skillRow(_ skill: MemoraSkill) -> some View {
    let isEnabled = !model.disabledSkillIDs.contains(skill.id)
    return HStack(spacing: MemoraSpacing.md) {
      Image(icon: skillIcon(skill), size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraIconMetrics.slot)
        .accessibilityHidden(true)
      Text(skill.name)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: MemoraSpacing.sm)
      Toggle("", isOn: Binding {
        isEnabled
      } set: { enabled in
        model.setSkillEnabled(skill.id, enabled: enabled)
      })
      .labelsHidden()
      .tint(MemoraPalette.action)
      .accessibilityLabel(skill.name)
    }
    .frame(minHeight: MemoraSpacing.touchTarget)
    .memoraEnter()
  }

  private func skillIcon(_ skill: MemoraSkill) -> MemoraIcon {
    guard let raw = skill.iconIdentifier, let icon = MemoraIcon(rawValue: raw) else {
      return .wandAndStars
    }
    return icon
  }

  private func agentRow(_ agent: ResidentAgent) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: .clock, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraIconMetrics.slot)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(agent.name.isEmpty ? "名前なし" : agent.name)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
        Text(agent.trigger.label)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
      Spacer(minLength: MemoraSpacing.sm)
      Toggle("", isOn: Binding {
        agent.isEnabled
      } set: { enabled in
        var updated = agent
        updated.isEnabled = enabled
        model.updateResident(updated)
      })
      .labelsHidden()
      .tint(MemoraPalette.action)
      .accessibilityLabel("\(agent.name.isEmpty ? "名前なし" : agent.name)を使う")
    }
    .frame(minHeight: MemoraSpacing.touchTarget)
    .memoraEnter()
  }
}
