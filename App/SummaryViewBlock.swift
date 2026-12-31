import SwiftUI

/// One picture in the text of a note, with the sentence it proves. Pressing it
/// opens the words it came from; holding it takes it off or puts it on the cover.
struct SummaryViewBlock: View {
  @Environment(MemoraModel.self) private var model
  var view: SummaryView
  var meetingID: UUID
  var tone: MemoraTone
  /// Off under a decision, which already says the same thing.
  var showsTitle = true

  var body: some View {
    let block = VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      if showsTitle {
        Text(view.title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
      }
      SummaryViewDrawing(view: view, tone: tone)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .contentShape(Rectangle())
    Group {
      if view.kind == .flashcards {
        // Every card is a button of its own.
        block
          .accessibilityElement(children: .contain)
          .contextMenu { menu }
      } else {
        block
          .onTapGesture { openSource() }
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(SummaryViewText.spoken(view))
          .accessibilityAddTraits(.isButton)
          .accessibilityHint("もとの発言を開きます")
          .accessibilityAction { openSource() }
          .contextMenu { menu }
      }
    }
  }

  /// Kept on each concrete branch so pictures and cards share one menu.
  @ViewBuilder
  private var menu: some View {
    Button("もとの発言を見る", icon: .textAlignleft) { openSource() }
    if SummaryViewPlacement.fitsCover(view) {
      Button("表紙に出す", icon: .arrowUp) { model.putOnCover(view, of: meetingID) }
    }
    Button("この絵を外す", icon: .xmark) { model.removeSummaryView(view, from: meetingID) }
  }

  private func openSource() {
    guard let source = view.items.first(where: { $0.state == .now })?.sourceSegmentID ?? view.items.compactMap(\.sourceSegmentID).first,
          let id = UUID(uuidString: source) else { return }
    model.openTranscript(of: meetingID, at: id)
  }
}

extension MemoraModel {
  /// Opens a note's transcript at one line, and plays from there when it can.
  func openTranscript(of meetingID: UUID, at segmentID: UUID) {
    guard let segment = meeting(id: meetingID)?.transcript.first(where: { $0.id == segmentID }) else { return }
    InteractionFeedback.shared.send(.tap)
    detailPlaybackRequest = DetailPlaybackRequest(meetingID: meetingID, time: segment.timestamp, segmentID: segmentID)
  }
}
