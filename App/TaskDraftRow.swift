import SwiftUI

/// Under a next step: the draft that is already there, the one being written,
/// or the single first question whether to prepare them at all.
struct TaskDraftRow: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  var task: MemoraTask
  /// Only the first suitable step of a meeting carries the question.
  var offersChoice: Bool
  @State private var center = TaskDraftCenter.shared
  @State private var isOpen = false

  var body: some View {
    Group {
      if let document = model.taskDraft(for: task.id) {
        readyCard(document)
      } else if center.preparing.contains(task.id) {
        HStack(spacing: MemoraSpacing.sm) {
          MemoraSpinner(size: 16, immediate: true)
          Text("下書きを作っています")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityElement(children: .combine)
      } else if let failure = center.failures[task.id] {
        failureRow(failure)
      } else if offersChoice, center.choice == .undecided,
                model.taskDraftDestination(for: task, userInitiated: true) != .unavailable {
        offer
      }
    }
    .animation(reduceMotion ? nil : MemoraMotion.control, value: center.preparing.contains(task.id))
    .sheet(isPresented: $isOpen) {
      if let document = model.taskDraft(for: task.id) {
        NavigationStack {
          DocumentDetailView(documentID: document.id, showsCloseButton: true)
        }
      }
    }
  }

  private func readyCard(_ document: MemoraDocument) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      isOpen = true
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        thumbnail(document)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(document.isUntouchedDraft ? "\(document.kind.label)の下書き" : document.displayTitle)
            .font(MemoraTypography.rowTitle)
            .fixedSize(horizontal: false, vertical: true)
          Text(detail(document))
            .font(MemoraTypography.metadata)
            .foregroundStyle(.memoraQuiet)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        MemoraDisclosureArrow()
      }
      .multilineTextAlignment(.leading)
      .padding(MemoraSpacing.md)
      .memoraTone(.suna)
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .contextMenu {
      Button("いらない", icon: .trash, role: .destructive) { model.declineTaskDraft(task.id) }
    }
    .accessibilityAction(named: "いらない") { model.declineTaskDraft(task.id) }
    .accessibilityIdentifier("meeting.task.draft")
    .memoraEnter()
  }

  private func detail(_ document: MemoraDocument) -> String {
    let size = document.kind == .slides ? "\(document.slides.count)枚" : "約\(max(50, document.markdown.count / 50 * 50))文字"
    return document.isUntouchedDraft ? "\(size) · できています" : size
  }

  @ViewBuilder
  private func thumbnail(_ document: MemoraDocument) -> some View {
    if document.kind == .slides, let page = SlidePageLayout.pages(for: document).first {
      SlideView(page: page)
        .frame(width: 84, height: 47)
        .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
        .allowsHitTesting(false)
    } else {
      Image(icon: document.kind.symbol, size: 24)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
    }
  }

  private var offer: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text("下書きを、先に作っておきますか？")
        .font(MemoraTypography.rowTitle)
      Text(offerDetail)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.memoraQuiet)
      let buttons = Group {
        Button("作っておく") {
          InteractionFeedback.shared.send(.success)
          center.choose(.on)
          model.makeTaskDraft(task.id, userInitiated: true)
          if let meetingID = task.meetingID { model.prepareTaskDrafts(meetingID: meetingID) }
        }
        .buttonStyle(MemoraButtonStyle(height: 44))
        .accessibilityIdentifier("meeting.task.draft.accept")
        Button("いらない") {
          InteractionFeedback.shared.send(.tap)
          center.choose(.off)
        }
        .font(MemoraTypography.secondary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .padding(.horizontal, MemoraSpacing.md)
        .contentShape(Rectangle())
        .buttonStyle(.plain)
        .accessibilityIdentifier("meeting.task.draft.refuse")
      }
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) { buttons }
      } else {
        HStack(spacing: MemoraSpacing.sm) { buttons }
      }
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraTone(.suna)
    .memoraEnter()
  }

  /// Names where the words go before the first draft is made.
  private var offerDetail: String {
    let place: String
    switch model.taskDraftDestination(for: task, userInitiated: true) {
    case .cloud:
      place = "会議の要約と発言の一部を、\(model.settingsAIConfiguration.llm.summaryDestination)へ送ります。1か月に\(TaskDraftPreferences.limit())件までです。"
    case .onDevice:
      place = "このiPhoneの中で作ります。"
    case .unavailable:
      place = "この記録はクラウドに送れず、このiPhoneのAIも使えないため、今は作れません。"
    }
    return "これからの会議でも、必要な宿題にだけ付けます。\(place)人に送ることはありません。"
  }

  private func failureRow(_ failure: String) -> some View {
    let message = Text("下書きは作れませんでした。\(failure)")
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
    let retry = Button("もう一度") {
      InteractionFeedback.shared.send(.tap)
      model.makeTaskDraft(task.id, userInitiated: true)
    }
    .font(MemoraTypography.metadata.weight(.semibold))
    .foregroundStyle(MemoraPalette.textPrimary)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .contentShape(Rectangle())
    .buttonStyle(.plain)
    return ViewThatFits(in: .horizontal) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        message
        Spacer(minLength: 0)
        retry
      }
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        message
        retry
      }
    }
  }
}
