import SwiftUI

/// One subject of a person: their own words with where they were said, the
/// notes it came up in, and a way to say it is wrong.
struct PersonTopicSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var person: Person
  var topic: PersonPage.Topic
  @State private var isRenaming = false
  @State private var isRemoving = false
  @State private var name = ""

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.section) {
          if !topic.quotes.isEmpty {
            section("\(PersonPage.called(person.name))の言葉") {
              rows(topic.quotes) { quote in
                row("「\(quote.text)」", detail: "\(MinutesDateFormat.shortDate(quote.date)) \(quote.meetingTitle) \(MemoraFormat.duration(quote.time))",
                    icon: .playFill, hint: "この発言を開きます") {
                  leave(to: .meetingCitation(quote.meetingID, quote.time))
                }
              }
            }
          }
          section("話したノート") {
            rows(topic.meetingIDs.compactMap { model.meeting(id: $0) }) { meeting in
              row(meeting.displayTitle, detail: MinutesDateFormat.relativeOrShortDateTime(meeting.createdAt),
                  icon: .chevronRight, hint: "ノートを開きます") { leave(to: .meeting(meeting.id)) }
            }
          }
          VStack(spacing: MemoraSpacing.sm) {
            Button("言い方を直す") {
              name = topic.name
              isRenaming = true
            }
            .buttonStyle(MemoraButtonStyle(emphasis: .secondary))
            Button("この話を消す") { isRemoving = true }
              .buttonStyle(MemoraButtonStyle(emphasis: .secondary))
          }
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.md)
        .frame(maxWidth: .infinity)
      }
      .background(MemoraPalette.background)
      .navigationTitle(topic.name)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .alert("言い方を直す", isPresented: $isRenaming) {
      TextField("話の名前", text: $name)
      Button("やめる", role: .cancel) {}
      Button("保存") {
        let text = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if model.updatePersonPage(person.id, { $0.topicNames = ($0.topicNames ?? [:]).merging([topic.key: text]) { _, new in new } }) { dismiss() }
      }
    }
    .alert("「\(topic.name)」を消しますか？", isPresented: $isRemoving) {
      Button("消す", role: .destructive) {
        if model.updatePersonPage(person.id, { $0.hiddenTopics = ($0.hiddenTopics ?? []) + [topic.key] }) { dismiss() }
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("このページに出なくなります。ノートはそのまま残ります。")
    }
  }

  private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(title)
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      content()
    }
  }

  private func rows<Item: Identifiable, Row: View>(_ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
        if index > 0 { MemoraRowDivider() }
        row(item)
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .memoraCard()
  }

  private func row(_ title: String, detail: String, icon: MemoraIcon, hint: String, action: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(title)
            .font(MemoraTypography.readingBody)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        Image(icon: icon, size: 14)
          .foregroundStyle(MemoraPalette.textSecondary)
          .accessibilityHidden(true)
      }
      .padding(.vertical, MemoraSpacing.md)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .combine)
    .accessibilityHint(hint)
  }

  private func leave(to route: LibraryRoute) {
    dismiss()
    model.push(route)
  }
}
