import SwiftUI

/// よく話すこと: up to three subjects that came back in several notes, on the
/// colour of the folder they were last talked about in. A colour is used once:
/// three tiles of one folder would be one dark block.
struct PersonTopicTiles: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  var topics: [PersonPage.Topic]
  var open: (PersonPage.Topic) -> Void

  var body: some View {
    if typeSize.isAccessibilitySize || topics.count == 1 {
      VStack(spacing: MemoraSpacing.sm) { ForEach(topics) { tile($0) } }
    } else if topics.count == 2 {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) { ForEach(topics) { tile($0) } }
        .fixedSize(horizontal: false, vertical: true)
    } else {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) {
        tile(topics[0], isLarge: true)
        VStack(spacing: MemoraSpacing.sm) { ForEach(topics.dropFirst()) { tile($0) } }
      }
      .fixedSize(horizontal: false, vertical: true)
    }
  }

  private func tile(_ topic: PersonPage.Topic, isLarge: Bool = false) -> some View {
    let own = tone(of: topic)
    let isRepeated = topics.prefix { $0.id != topic.id }.contains { tone(of: $0) == own }
    return Button {
      InteractionFeedback.shared.send(.tap)
      open(topic)
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(topic.name)
          .summaryType(isLarge ? .answer : .strong, weight: .semibold)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: MemoraSpacing.xs)
        Text("ノート\(topic.meetingIDs.count)件")
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
      }
      .padding(MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: 76, maxHeight: .infinity, alignment: .topLeading)
      .modifier(PersonTopicSurface(tone: isRepeated ? nil : own))
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("person.topic.\(topic.key)")
  }

  private func tone(of topic: PersonPage.Topic) -> MemoraTone {
    topic.meetingIDs.first.flatMap { model.meeting(id: $0) }.map { model.tone(for: $0) } ?? .suna
  }
}

private struct PersonTopicSurface: ViewModifier {
  var tone: MemoraTone?

  @ViewBuilder func body(content: Content) -> some View {
    if let tone {
      content.memoraTone(tone)
    } else {
      content.foregroundStyle(MemoraPalette.textPrimary).memoraCard()
    }
  }
}
