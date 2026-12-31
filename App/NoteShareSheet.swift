import MessageUI
import SwiftUI

/// Decides who a note is for before anything leaves the app: the reader sets
/// what goes in, the text can be read and corrected, and the person sends it.
struct NoteShareSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meeting: Meeting

  @State private var reader: SummaryShare.Reader = .attended
  @State private var parts: Set<SummaryShare.Part> = []
  @State private var form: SummaryShare.Form = .mail
  /// Text the person corrected. It is what is sent until the choice changes.
  @State private var edits: [SummaryShare.Form: String] = [:]
  @State private var pending: Choice?
  @State private var share: SummaryShare?
  @State private var mail: MailDraft?
  @State private var files: Payload?
  @State private var isMaking = false
  @State private var failure: String?
  @State private var isCopied = false
  @FocusState private var isEditing: Bool

  private struct Choice {
    var reader: SummaryShare.Reader
    var parts: Set<SummaryShare.Part>
  }

  private struct Payload: Identifiable {
    let id = UUID()
    var items: [Any]
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        if let share {
          VStack(alignment: .leading, spacing: MemoraSpacing.section) {
            readers(share)
            contents(share)
            wording(share)
          }
          .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.top, MemoraSpacing.md)
          .padding(.bottom, bottomRoom)
          .frame(maxWidth: .infinity)
        }
      }
      .scrollDismissesKeyboard(.interactively)
      .background(MemoraPalette.background)
      .safeAreaInset(edge: .bottom, spacing: 0) { if !isEditing { actions } }
      .navigationTitle("送る")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
        ToolbarItemGroup(placement: .keyboard) {
          Spacer()
          Button("完了") { isEditing = false }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .onAppear {
      guard share == nil else { return }
      let made = model.summaryShare(of: meeting)
      share = made
      parts = made.startingParts(for: reader)
    }
    .onChange(of: form) { _, _ in isCopied = false }
    .alert("直した文を作り直しますか", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
      Button("やめる", role: .cancel) {}
      Button("作り直す") { if let pending { apply(pending) } }
    } message: {
      Text("選び直すと、自分で直したところは消えます。")
    }
    .alert("作れませんでした", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(failure ?? "")
    }
    .sheet(item: $mail) { draft in
      MailComposer(draft: draft) { mail = nil }.ignoresSafeArea()
    }
    .sheet(item: $files) { payload in
      ActivityView(items: payload.items) { _ in ArtifactExportFile.removeTemporary(payload.items) }
    }
  }

  // MARK: - Who

  private func readers(_ share: SummaryShare) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      heading("だれに")
      ForEach(SummaryShare.Reader.allCases, id: \.self) { item in
        let isChosen = item == reader
        Button {
          InteractionFeedback.shared.send(.selection)
          choose(Choice(reader: item, parts: share.startingParts(for: item)))
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text(item.title)
                .font(MemoraTypography.rowTitle)
              Text(item.explanation)
                .font(MemoraTypography.secondary)
                .foregroundStyle(isChosen ? MemoraPalette.actionLabel : MemoraPalette.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if isChosen { Image(icon: .checkmark, size: MemoraIconMetrics.glyph) }
          }
          .multilineTextAlignment(.leading)
          .foregroundStyle(isChosen ? MemoraPalette.actionLabel : MemoraPalette.textPrimary)
          .padding(MemoraSpacing.lg)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(isChosen ? MemoraPalette.action : MemoraPalette.card,
                      in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("share.reader.\(item.rawValue)")
      }
    }
  }

  // MARK: - What

  private func contents(_ share: SummaryShare) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      heading("入れるもの")
        .padding(.bottom, MemoraSpacing.sm)
      if share.available.isEmpty {
        Text("要約がまだないので、送れるのは題名と日だけです。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      ForEach(share.available, id: \.self) { part in
        if part == .internalNotes, reader == .outside {
          HStack(spacing: MemoraSpacing.sm) {
            Text(part.title(for: reader))
              .font(MemoraTypography.body)
            Spacer(minLength: MemoraSpacing.sm)
            Image(icon: .lock, size: 16)
              .accessibilityHidden(true)
            Text("送らない")
              .font(MemoraTypography.secondary)
          }
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minHeight: MemoraSpacing.rowMinHeight)
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("share.part.locked")
        } else {
          Toggle(isOn: Binding(get: { parts.contains(part) }, set: { isOn in
            choose(Choice(reader: reader, parts: isOn ? parts.union([part]) : parts.subtracting([part])))
          })) {
            Text(part.title(for: reader))
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
          .frame(minHeight: MemoraSpacing.rowMinHeight)
          .tint(MemoraPalette.switchOn)
          .accessibilityIdentifier("share.part.\(part.rawValue)")
        }
        MemoraRowDivider()
      }
    }
  }

  // MARK: - Wording

  private func wording(_ share: SummaryShare) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      heading("文面")
      MemoraSectionPicker(items: SummaryShare.Form.allCases, selection: $form, title: \.title, compact: true)
        .accessibilityIdentifier("share.form")
      TextField("文面", text: Binding(get: { text(form, share) }, set: { value in
        if value != text(form, share) { edits[form] = value }
      }), axis: .vertical)
        .font(MemoraTypography.readingBody)
        .lineSpacing(MemoraTypography.readingLineSpacing)
        .foregroundStyle(MemoraPalette.textPrimary)
        .focused($isEditing)
        .padding(MemoraSpacing.lg)
        .memoraCard()
        .accessibilityIdentifier("share.text")
      Text(footnote)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
  }

  // MARK: - Send

  private var actions: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: MemoraSpacing.sm)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
    return layout {
      action("メール", icon: .envelope, id: "mail") { sendMail() }
      action("チャット", icon: .chatBubble, id: "chat") { sendText(.chat) }
      action("PDF", icon: .docText, id: "pdf") { makeFile { try await NoteShareRenderer.pdf($0, tone: $1) } }
      action("画像", icon: .photo, id: "image") { makeFile { try NoteShareRenderer.image($0, tone: $1) } }
      action(isCopied ? "コピー済み" : "コピー", icon: isCopied ? .checkmark : .docOnDoc, id: "copy") { copy() }
    }
    .disabled(isMaking || share == nil)
    .opacity(isMaking ? 0.4 : 1)
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.sm)
    .background(MemoraPalette.background, ignoresSafeAreaEdges: .bottom)
  }

  @ViewBuilder
  private func action(_ title: String, icon: MemoraIcon, id: String, perform: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      perform()
    } label: {
      if typeSize.isAccessibilitySize {
        Label(title, icon: icon)
          .font(MemoraTypography.body)
          .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      } else {
        VStack(spacing: MemoraSpacing.xs) {
          Image(icon: icon, size: MemoraIconMetrics.glyph)
            .frame(width: MemoraSpacing.rowMinHeight, height: MemoraSpacing.rowMinHeight)
            .memoraGlass(in: Circle(), interactive: true, backed: false)
          Text(title)
            .font(MemoraTypography.metadata)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
      }
    }
    .buttonStyle(.plain)
    .foregroundStyle(MemoraPalette.textPrimary)
    .accessibilityLabel(title)
    .accessibilityIdentifier("share.action.\(id)")
  }

  private func heading(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.sectionHeading)
      .foregroundStyle(MemoraPalette.textPrimary)
      .accessibilityAddTraits(.isHeader)
  }

  private func text(_ form: SummaryShare.Form, _ share: SummaryShare) -> String {
    edits[form] ?? share.text(for: reader, form: form, parts: parts)
  }

  /// While typing, the last lines of a long text need room above the keyboard.
  private var bottomRoom: CGFloat { isEditing ? 4 * MemoraSpacing.group : MemoraSpacing.xxl }

  private var footnote: String {
    if !edits.isEmpty { return "直した文は、メール・チャット・コピーに使います。PDFと画像には入りません。" }
    return reader == .outside ? "自分たちだけの話が残っていないか、送る前に読んでください。" : "押すと、文を直せます。"
  }

  private func choose(_ choice: Choice) {
    guard choice.reader != reader || choice.parts != parts else { return }
    if edits.isEmpty { apply(choice) } else { pending = choice }
  }

  private func apply(_ choice: Choice) {
    withAnimation(reduceMotion ? nil : MemoraMotion.control) {
      reader = choice.reader
      parts = choice.parts
      edits = [:]
      isCopied = false
    }
    pending = nil
  }

  private func sendMail() {
    guard let share else { return }
    guard MFMailComposeViewController.canSendMail() else { return sendText(.mail) }
    mail = MailDraft(recipients: [], subject: subject, body: text(.mail, share))
  }

  private func sendText(_ form: SummaryShare.Form) {
    guard let share else { return }
    files = Payload(items: [MeetingShareItem(subject: subject, text: text(form, share))])
  }

  private func copy() {
    guard let share else { return }
    UIPasteboard.general.string = text(form, share)
    InteractionFeedback.shared.send(.success)
    isCopied = true
  }

  /// A customer sees the name of the talk, not one's own way of filing notes.
  private var subject: String { reader == .outside ? meeting.displayTitle : meeting.datedListTitle }

  private func makeFile(_ make: @escaping @MainActor (SummaryShare, MemoraTone) async throws -> URL) {
    guard let share, !isMaking else { return }
    isMaking = true
    let document = share.document(for: reader, parts: parts)
    let tone = model.tone(for: meeting)
    Task {
      defer { isMaking = false }
      do { files = Payload(items: [try await make(document, tone)]) }
      catch { failure = "もう一度試してください。空き容量が少ないと、作れないことがあります。" }
    }
  }
}

extension SummaryShare.Reader {
  var title: String {
    switch self {
    case .attended: "一緒に出た人"
    case .absent: "出ていない人"
    case .outside: "お客さん・社外の人"
    }
  }

  var explanation: String {
    switch self {
    case .attended: "決まったことと、残っていること"
    case .absent: "はじめの説明と、話したことも入れる"
    case .outside: "理由と自分のメモは抜く"
    }
  }
}

extension SummaryShare.Form {
  var title: String { self == .mail ? "メール" : "チャット" }
}

extension MemoraModel {
  /// The note as it can be sent, with when it was and who was there.
  func summaryShare(of meeting: Meeting) -> SummaryShare {
    let owner = ownerNames.first { $0 != "自分" }
    let names = participants(in: meeting.id).map { $0.name == "自分" ? owner ?? $0.name : $0.name }
    let length = meeting.duration > 0 ? MemoraFormat.durationLabel(meeting.duration) : nil
    let people = names.isEmpty ? nil : names.joined(separator: "、")
    return SummaryShare.make(meeting: meeting, tasks: tasks, date: MinutesDateFormat.shortDate(meeting.recordingDate),
                             place: [length, people].compactMap { $0 }.joined(separator: " · "), owner: owner)
  }
}
