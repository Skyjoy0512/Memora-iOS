import SwiftUI

struct ComposerMentionStrip: View {
  @Environment(MemoraModel.self) private var model
  var mentions: [ComposerMention]
  var scope: AIQueryScope = .global
  var remove: (ComposerMention) -> Void
  @State private var inspectedPlugin: AIPlugin?

  var body: some View {
    let plugins = mentions.map { mention in
      var plugin = model.pluginInfo(for: mention)
      switch scope {
      case .global where mention.pluginID.hasPrefix("source:"):
        plugin.state = .unavailable("この資料は所属フォルダ内のAsk AIで指定してください。")
      case .space(let projectID):
        if model.projectMentionSelection([mention.pluginID], projectID: projectID) == nil {
          plugin.state = .unavailable("現在のフォルダでは利用できない指定です。所属・送信許可・対応ツールを確認してください。")
        }
      case .file:
        plugin.state = .unavailable("記録単体の会話では@指定は利用できません。全体のAsk AIかフォルダ内で指定してください。")
      case .journal:
        plugin.state = .unavailable("この期間の質問では@指定は利用できません。")
      default: break
      }
      return plugin
    }
    FlowLayout(spacing: 8, lineSpacing: MemoraSpacing.xs) {
      ForEach(mentions) { mention in
        let plugin = plugins.first { $0.id == mention.pluginID }
        let icon = plugin?.icon ?? AIPluginIcon.resolve(pluginID: mention.pluginID, name: mention.label)
        HStack(spacing: 0) {
          Button { inspectedPlugin = plugin } label: {
            HStack(spacing: 6) {
              AIPluginIconView(icon: icon)
              Text(mention.label).lineLimit(1)
            }
            .padding(.leading, MemoraSpacing.md).padding(.trailing, MemoraSpacing.xs).frame(minHeight: 44)
            .contentShape(Rectangle())
          }
          .accessibilityLabel("\(mention.label)、\(plugin?.state.label ?? "指定した記録")、情報を表示")
          MemoraIconButton("\(mention.label)の指定を削除", icon: .xmark) { remove(mention) }
        }
        .font(MemoraTypography.metadata)
        .buttonStyle(.plain)
        .modifier(MentionChipSurface(tone: recordTone(mention)))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .preservesComposerFocus()
    .sheet(item: $inspectedPlugin) { plugin in
      NavigationStack {
        MemoraForm {
          Section {
            HStack {
              AIPluginIconView(icon: plugin.icon)
              Text(plugin.name)
            }
            Text(plugin.summary)
            LabeledContent("状態", value: plugin.state.label)
            LabeledContent("料金", value: plugin.cost.rawValue)
            if let reason = plugin.state.reason { Text(reason).font(.footnote) }
          }
          Section("権限") { ForEach(plugin.permissions, id: \.self) { Text($0) } }
        }
        .navigationTitle(plugin.name).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) { ToolbarIconButton("閉じる", icon: .xmark) { inspectedPlugin = nil } } }
      }
    }
  }

  /// A record keeps its folder's colour here too. Files and tools stay plain.
  private func recordTone(_ mention: ComposerMention) -> MemoraTone? {
    guard mention.pluginID.hasPrefix("record:"),
          let id = UUID(uuidString: String(mention.pluginID.dropFirst(7))),
          let meeting = model.meeting(id: id) else { return nil }
    return model.tone(for: meeting)
  }
}

private struct MentionChipSurface: ViewModifier {
  var tone: MemoraTone?

  func body(content: Content) -> some View {
    if let tone {
      content.memoraTone(tone, radius: MemoraSpacing.touchTarget / 2)
    } else {
      content.background(MemoraPalette.secondaryBackground, in: Capsule())
    }
  }
}
