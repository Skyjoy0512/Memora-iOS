import SwiftUI

/// The top of a note whose summary has something to say first: the name, when
/// it was, one sentence, and a small picture beside one line of explanation.
struct NoteCoverSummary: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  var meeting: Meeting
  var details: String
  var line: String
  var note: String?
  var view: SummaryView?
  var showPerson: (UUID) -> Void
  var showPeople: () -> Void
  @State private var isEditing = false
  @State private var draft = ""

  var body: some View {
    let people = model.participants(in: meeting.id)
    VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
      HStack(alignment: .top, spacing: MemoraSpacing.md) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(meeting.displayTitle)
            .summaryType(.answer, weight: .semibold)
            .memoraTitleReveal()
            .accessibilityAddTraits(.isHeader)
          Text(details)
            .font(MemoraTypography.secondary)
            .foregroundStyle(.memoraQuiet)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        if !people.isEmpty, !typeSize.isAccessibilitySize { faces(people) }
      }
      Text(line)
        .summaryType(.sentence, weight: .regular)
        .lineSpacing(MemoraSpacing.xs)
        .fixedSize(horizontal: false, vertical: true)
        .contextMenu { menu }
        .memoraEnter()
      if let view {
        picture(view)
      } else if let note {
        explanation(note)
      }
    }
    .alert("表紙の1文", isPresented: $isEditing) {
      TextField("1文", text: $draft)
      Button("やめる", role: .cancel) {}
      Button("保存") {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        model.updateSummaryPresentation(meeting.id) { $0.line = text }
      }
    }
  }

  private func faces(_ people: [Person]) -> some View {
    Menu {
      ForEach(people) { person in
        Button(person.name) { showPerson(person.id) }
      }
      Divider()
      Button("参加者を直す", icon: .personBadgePlus, action: showPeople)
    } label: {
      HStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
        ForEach(people.prefix(3)) { person in
          PersonAvatar(name: person.name, size: 30, photoData: person.photoData)
        }
        if people.count > 3 {
          Text("+\(people.count - 3)")
            .font(MemoraTypography.metadata)
            .foregroundStyle(.memoraQuiet)
        }
      }
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("参加者、\(people.map(\.name).joined(separator: "、"))")
    .accessibilityHint("人のページを開くか、参加者を直します")
  }

  private func picture(_ view: SummaryView) -> some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.lg))
      : AnyLayout(HStackLayout(alignment: .center, spacing: MemoraSpacing.lg))
    return layout {
      SummaryViewDrawing(view: view, tone: model.tone(for: meeting), isCompact: true)
        .frame(maxWidth: note == nil || typeSize.isAccessibilitySize ? .infinity : 232, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { openSource(view) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SummaryViewText.spoken(view))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("もとの発言を開きます")
        .accessibilityAction { openSource(view) }
        .contextMenu {
          Button("もとの発言を見る", icon: .textAlignleft) { openSource(view) }
          Button("この絵を外す", icon: .xmark) { model.removeSummaryView(view, from: meeting.id) }
          menu
        }
      if let note { explanation(note) }
    }
  }

  private func explanation(_ text: String) -> some View {
    Text(text)
      .font(MemoraTypography.secondary)
      .lineSpacing(MemoraSpacing.xxs)
      .foregroundStyle(.memoraQuiet)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .memoraEnter()
  }

  private var menu: some View {
    Button("この1文を直す", icon: .pencil) {
      draft = line
      isEditing = true
    }
  }

  private func openSource(_ view: SummaryView) {
    let id = view.items.first { $0.state == .now }?.sourceSegmentID ?? view.items.compactMap(\.sourceSegmentID).first
    guard let segment = id.flatMap(UUID.init(uuidString:)) else { return }
    model.openTranscript(of: meeting.id, at: segment)
  }
}
