import SwiftUI

/// What Ask AI remembers and the skills it may use.
struct AIMemoryView: View {
  @Environment(MemoraModel.self) private var model
  @State private var editing: AIMemory?
  @State private var showsAllMemories = false

  var body: some View {
    @Bindable var model = model
    let memories = model.visibleAIMemories
    let topMemories = Array(memories.prefix(2))
    let skills = Array(model.skillCatalog.prefix(2))

    MemoraForm {
      Section {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Text(memories.isEmpty ? "これから覚えます" : "\(memories.count)つ覚えています")
            .memoraCalmTitle(28)
            .accessibilityAddTraits(.isHeader)
          Text("覚えたことを、回答に生かします")
            .font(MemoraTypography.secondary)
            .foregroundStyle(.memoraQuiet)
          Spacer(minLength: MemoraSpacing.sm)
          HStack(alignment: .bottom, spacing: MemoraSpacing.md) {
            MemoraLivingIllustration(illustration: .notebook, width: 100)
            Spacer(minLength: 0)
            Toggle(isOn: $model.isAIMemoryEnabled) {
              Text("記憶を使う")
                .font(MemoraTypography.body)
            }
            .tint(MemoraPalette.switchOn)
            .accessibilityHint("オンのとき、Ask AIは覚えた内容と、関係しそうな過去の会話を参考に答えます。「〇〇を覚えておいて」と頼むと追加されます。")
          }
        }
        .padding(MemoraSpacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .memoraTone(.suna)
        .listRowSeparator(.hidden)
        .memoraEnter()
        .listRowBackground(MemoraToneFill(tone: .suna))
      }

      Section {
        if memories.isEmpty {
          MemoraEmptyNote("Ask AIで「覚えておいて」と頼むと、ここに並びます")
        } else {
          ForEach(topMemories) { memory in
            memoryRow(memory)
          }
        }
      } header: {
        MemoraFormHeader {
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            Text("覚えていること")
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
          Text("スキル")
        }
      } footer: {
        MemoraFormFooter {
          Text("質問に合うものだけを、選んだAIに送ります。")
        }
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
        }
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
      .memoraFormRow()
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
      .tint(MemoraPalette.switchOn)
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
}
