import SwiftUI
import UIKit

/// The finished research report: the answer itself, a breakdown built only
/// from numbers written in the answer, what still needs checking and every
/// source behind it.
struct WebResearchDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage("memora.askAI.workMode") private var isWorkMode = false
  var reportID: UUID
  var openProjectAction: ((UUID) -> Void)?
  @State private var artifactError: String?
  @State private var creatingArtifact = false
  @State private var isSaving = false
  @State private var sharingText: AIAnswerTextPresentation?
  @State private var showsDetails = false
  @State private var followUp = ""
  @State private var followUpAttachment: AIAttachment?
  @State private var followUpError: String?

  var body: some View {
    if let report = model.webResearch(id: reportID) {
      let sent = sentSources(report)
      ZStack {
        MemoraPalette.background.ignoresSafeArea()
        ScrollView {
          VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
            reportHeader(report)
            if isBusy(report) {
              HStack(spacing: MemoraSpacing.md) {
                MemoraLoadingLabel(label: report.status == .writing ? "結果をまとめています" : "Webを検索しています")
                Spacer(minLength: MemoraSpacing.sm)
                Button("停止") { model.stopResearch(reportID) }
                  .font(MemoraTypography.secondary)
                  .frame(minHeight: MemoraSpacing.touchTarget)
              }
            } else if report.status == .searching || report.status == .writing {
              Text("前の調査は中断されています。自動で再送はしません。")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            if let error = report.error {
              Text(error)
                .font(MemoraTypography.secondary)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            if !report.answer.isEmpty {
              answerBlocks(report, sent: sent)
            }
            optionalSections(report)
          }
          .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.top, MemoraSpacing.sm)
          .padding(.bottom, MemoraSpacing.xxl)
          .frame(maxWidth: .infinity)
        }
        .tracksRootTabScroll()
      }
      .safeAreaInset(edge: .top, spacing: 0) {
        topBar(report)
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        if canFollowUp(report) {
          followUpBar(report)
        }
      }
      .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $isSaving) { WebResearchSaveSheet(reportID: reportID) }
      .sheet(item: $sharingText) { presentation in ActivityView(items: [presentation.text]) }
      .alert("成果物を保存できませんでした", isPresented: Binding(get: { artifactError != nil }, set: { if !$0 { artifactError = nil } })) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text(artifactError ?? "")
      }
      .alert("この調査について", isPresented: $showsDetails) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text(detailMessage(report))
      }
    } else {
      MemoraEmptyState(illustration: .search, title: "調査が見つかりません")
    }
  }

  private func isBusy(_ report: WebResearchReport) -> Bool {
    model.webResearchBusyIDs.contains(reportID)
  }

  private func sentSources(_ report: WebResearchReport) -> [WebResearchSource] {
    let sent = report.sources.filter { report.sentSourceIDs?.contains($0.id) == true }
    return sent.isEmpty ? report.sources : sent
  }

  private func reportHeader(_ report: WebResearchReport) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(report.query)
        .memoraDrawingTitle()
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
      Text(metadataLine(report))
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
  }

  private func metadataLine(_ report: WebResearchReport) -> String {
    var parts = [AIAnswerSourceViews.stamp(report.createdAt), "Web \(report.sources.count)件"]
    if let records = ResearchPlan.recordCount(in: report), records > 0 {
      parts.append("記録 \(records)件")
    }
    return parts.joined(separator: " · ")
  }

  private func topBar(_ report: WebResearchReport) -> some View {
    ZStack {
      Text("調べたこと")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      HStack(spacing: MemoraSpacing.sm) {
        singleGlassButton("戻る", icon: .chevronLeft) { dismiss() }
        Spacer(minLength: MemoraSpacing.touchTarget)
        HStack(spacing: 0) {
          glassButton("共有", icon: .squareAndArrowUp) {
            sharingText = AIAnswerTextPresentation(text: shareText(report))
          }
          .disabled(report.answer.isEmpty)
          Menu {
            if !report.answer.isEmpty, !isBusy(report) {
              Button("Wordの成果物として保存", icon: .docRichtext) {
                creatingArtifact = true
                Task {
                  defer { creatingArtifact = false }
                  do {
                    let id = try await model.saveResearchDocument(reportID)
                    dismiss()
                    model.push(.document(id))
                  } catch {
                    artifactError = error.localizedDescription
                  }
                }
              }
              .disabled(creatingArtifact)
            }
            if let projectID = report.savedProjectID {
              if model.space(id: projectID) != nil {
                Button("保存先を開く", icon: .folder) {
                  if let openProjectAction { openProjectAction(projectID) }
                  else { dismiss(); model.openProject(projectID) }
                }
              }
            } else if !report.sources.isEmpty, !isBusy(report) {
              Button("フォルダにまとめる", icon: .folderBadgePlus) { isSaving = true }
            }
            Divider()
            Button("この調査について", icon: .infoCircle) { showsDetails = true }
          } label: {
            ToolbarIconGlyph(icon: .ellipsis)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("その他")
        }
        .memoraGlass(in: Capsule(), interactive: true, backed: false)
      }
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.top, MemoraSpacing.xs)
    .padding(.bottom, MemoraSpacing.sm)
  }

  private func glassButton(_ title: String, icon: MemoraIcon, action: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      ToolbarIconGlyph(icon: icon)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
  }

  private func singleGlassButton(_ title: String, icon: MemoraIcon, action: @escaping () -> Void) -> some View {
    glassButton(title, icon: icon, action: action)
      .memoraGlass(in: Circle(), interactive: true, backed: false)
  }

  private func shareText(_ report: WebResearchReport) -> String {
    var lines = [report.query, "", report.answer]
    if !report.sources.isEmpty {
      lines.append("")
      lines.append("取得した資料:")
      lines.append(contentsOf: report.sources.map { "- \($0.title) \($0.url.absoluteString)" })
    }
    return lines.joined(separator: "\n")
  }

  private func detailMessage(_ report: WebResearchReport) -> String {
    var lines = [report.mode.label, "日時: \(MemoraFormat.dateTime(report.createdAt))"]
    if let engine = report.engineLabel {
      lines.append("使ったAI: \(engine)" + (report.modelLabel.map { " · \($0)" } ?? ""))
    }
    if let events = report.progressEvents, !events.isEmpty {
      lines.append("工程: \(events.count)件")
    }
    return lines.joined(separator: "\n")
  }

  // MARK: - Answer blocks

  @ViewBuilder
  private func answerBlocks(_ report: WebResearchReport, sent: [WebResearchSource]) -> some View {
    let blocks = MarkdownBlockParser.blocks(for: report.answer)
    let sourceLookup = Dictionary(uniqueKeysWithValues: sent.enumerated().map { ($0.offset + 1, $0.element) })
    VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
      ForEach(blocks.indices, id: \.self) { index in
        let block = blocks[index]
        switch block {
        case .heading(let level, let text):
          headingRow(text, level: level, blocks: blocks, index: index)
        case .paragraph(let text):
          MarkdownBlockView.inline(WebResearchContext.markdownLinked(text, sent: sent))
            .font(MemoraTypography.readingBody)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineSpacing(MemoraTypography.readingLineSpacing)
            .fixedSize(horizontal: false, vertical: true)
            .tint(MemoraPalette.textSecondary)
        case .bullet(let level, let marker, let text):
          bulletRow(level: level, marker: marker, text: text, sent: sent)
        case .table(let header, let rows):
          if let breakdown = ResearchBreakdown(header: header, rows: rows) {
            ResearchBreakdownCard(breakdown: breakdown)
          } else {
            AIResponseTable(header: header, rows: rows)
          }
        case .quote(let text):
          MarkdownBlockView(block: .quote(text))
        case .code(let language, let text):
          MarkdownBlockView(block: .code(language: language, text: text))
        case .rule:
          MarkdownBlockView(block: .rule)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .environment(\.openURL, OpenURLAction { url in
      if url.scheme == WebResearchContext.citationScheme {
        guard let number = Int(url.host ?? ""), let source = sourceLookup[number] else { return .discarded }
        InteractionFeedback.shared.send(.tap)
        openURL(source.url)
        return .handled
      }
      return .systemAction
    })
  }

  private func headingRow(_ text: String, level: Int, blocks: [MarkdownBlock], index: Int) -> some View {
    let isCheckHeading = text.contains("たしかめ")
    let count = isCheckHeading ? followingBulletCount(blocks, after: index) : nil
    return HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Text(text)
        .font(level <= 2 ? MemoraTypography.sectionHeading : MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
      if let count {
        Spacer(minLength: MemoraSpacing.sm)
        Text("\(count)件")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
  }

  private func followingBulletCount(_ blocks: [MarkdownBlock], after index: Int) -> Int {
    var count = 0
    for block in blocks.dropFirst(index + 1) {
      switch block {
      case .bullet: count += 1
      case .paragraph, .heading, .table, .rule, .quote, .code: return count
      }
    }
    return count
  }

  private func bulletRow(level: Int, marker: MarkdownBlock.Marker, text: String, sent: [WebResearchSource]) -> some View {
    let indent = CGFloat(min(level, 4)) * MemoraSpacing.md
    return HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Group {
        switch marker {
        case .dot:
          Text("・")
        case .number(let number):
          Text("\(number).").monospacedDigit()
        case .checkbox(let isChecked):
          Image(icon: isChecked ? .checkmarkSquare : .square, size: 16)
        }
      }
      .font(MemoraTypography.body)
      .foregroundStyle(MemoraPalette.textSecondary)
      .frame(minWidth: MemoraSpacing.md, alignment: .leading)
      .accessibilityHidden(true)
      MarkdownBlockView.inline(WebResearchContext.markdownLinked(text, sent: sent))
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineSpacing(MemoraTypography.readingLineSpacing)
        .fixedSize(horizontal: false, vertical: true)
        .tint(MemoraPalette.textSecondary)
    }
    .padding(.leading, indent)
    .accessibilityElement(children: .combine)
  }

  // MARK: - Sources, gaps, process

  @ViewBuilder
  private func optionalSections(_ report: WebResearchReport) -> some View {
    let sent = sentSources(report)
    let sentIDs = Set(sent.map(\.id))
    let orderedSources = sent + report.sources.filter { !sentIDs.contains($0.id) }
    let answerHasCheckHeading = report.answer.contains("たしかめた方がよいこと") || report.answer.contains("確かめた方がよいこと")
    if let gaps = report.coverageGaps, !gaps.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          Text(answerHasCheckHeading ? "根拠の確認事項" : "たしかめた方がよいこと")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text("\(gaps.count)件")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          ForEach(gaps, id: \.self) { gap in
            Text("・" + gap)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
    }
    if !report.sources.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        Text("取得した資料（\(report.sources.count)件）")
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        AIAnswerSourceViews.SourceCard {
          ForEach(Array(orderedSources.enumerated()), id: \.element.id) { index, source in
            DisclosureGroup {
              VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
                Text(source.text)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .fixedSize(horizontal: false, vertical: true)
                  .textSelection(.enabled)
                Button("元のページを開く") {
                  InteractionFeedback.shared.send(.tap)
                  openURL(source.url)
                }
                .font(MemoraTypography.secondary)
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(minHeight: MemoraSpacing.touchTarget)
              }
              .padding(.leading, MemoraSpacing.xl)
              .padding(.bottom, MemoraSpacing.md)
            } label: {
              AIAnswerSourceViews.WebRow(source: source, number: index < sent.count ? index + 1 : nil,
                                         showsDisclosureArrow: false)
            }
            .disclosureGroupStyle(ResearchSourceDisclosureStyle())
            .tint(MemoraPalette.textPrimary)
            if index < orderedSources.count - 1 { MemoraRowDivider() }
          }
        }
      }
    }
    if let events = report.progressEvents, !events.isEmpty {
      DisclosureGroup("実行した工程") {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          ForEach(Array(events.enumerated()), id: \.offset) { _, event in
            Text(event)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, MemoraSpacing.sm)
      }
      .font(MemoraTypography.secondary)
      .foregroundStyle(MemoraPalette.textPrimary)
    }
    DisclosureGroup("検索語") {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        ForEach(report.queries, id: \.self) { query in
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(query)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text(report.completedQueries?.contains(query) == true ? "取得済み" : "未完了")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.top, MemoraSpacing.sm)
    }
    .font(MemoraTypography.secondary)
    .foregroundStyle(MemoraPalette.textPrimary)
  }

  private func canFollowUp(_ report: WebResearchReport) -> Bool {
    !isBusy(report) && followUpContext(report) != nil
  }

  /// A capped snapshot of the finished report and its sent sources, so a
  /// follow-up answer rests on the same material the person is reading.
  private func followUpContext(_ report: WebResearchReport) -> String? {
    let answer = report.answer.trimmingCharacters(in: .whitespacesAndNewlines)
    let sent = sentSources(report)
    guard !answer.isEmpty || !sent.isEmpty else { return nil }
    let cap = 6_000
    var text = "調べたレポート「\(report.query)」\n"
    if !answer.isEmpty {
      let bodyLimit = sent.isEmpty ? max(400, cap - text.count - 20) : 3_600
      text += "本文:\n" + String(answer.prefix(bodyLimit)) + "\n"
    }
    if !sent.isEmpty, text.count < cap - 180 {
      text += "出典:\n"
      for (index, source) in sent.enumerated() {
        let remaining = cap - text.count
        guard remaining > 140 else { break }
        let header = "【Web\(index + 1)】\(source.title.prefix(120))（\(source.url.host ?? "Web")）\n"
        let allowance = max(40, remaining - header.count - 2)
        text += header + String(source.text.prefix(allowance)) + "\n\n"
      }
    }
    return String(text.prefix(cap))
  }

  private func followUpBar(_ report: WebResearchReport) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      if let followUpError {
        Text(followUpError)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.danger)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, MemoraSpacing.screen)
      }
      AIComposerBar(
        text: $followUp,
        attachment: $followUpAttachment,
        placeholder: "この内容に質問",
        isConversation: false,
        offersIdleVoiceInput: false,
        allowsAttachments: false,
        onSubmit: { _ in
          let trimmed = followUp.trimmingCharacters(in: .whitespacesAndNewlines)
          guard !trimmed.isEmpty else { return false }
          guard let context = followUpContext(report) else {
            followUpError = "この調査の内容を質問に渡せませんでした。"
            return false
          }
          guard model.sendAIChat(trimmed, backgroundContext: context) else {
            followUpError = model.aiRequestRefusalMessage ?? "送信できませんでした。入力は残っています。"
            return false
          }
          followUpError = nil
          isWorkMode = false
          dismiss()
          return true
        }
      )
      .padding(.horizontal, MemoraSpacing.screen)
    }
    .padding(.top, MemoraSpacing.xs)
    .padding(.bottom, MemoraSpacing.sm)
    .background(MemoraPalette.background)
  }
}

/// Keeps one rotating arrow inside the source card's trailing padding while
/// DisclosureGroup continues to own the expanded state and accessibility.
private struct ResearchSourceDisclosureStyle: DisclosureGroupStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        InteractionFeedback.shared.send(.tap)
        withAnimation(reduceMotion ? nil : MemoraMotion.control) {
          configuration.isExpanded.toggle()
        }
      } label: {
        HStack(spacing: 0) {
          configuration.label
          MemoraDisclosureArrow()
            .rotationEffect(.degrees(configuration.isExpanded ? 90 : 0))
            .padding(.trailing, MemoraSpacing.lg)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      if configuration.isExpanded {
        configuration.content
      }
    }
  }
}

/// A numeric table from the answer body, drawn as bars using only those numbers.
private struct ResearchBreakdown {
  struct Row: Identifiable {
    var id: Int
    var label: String
    var valueText: String
    var value: Double
  }

  var rows: [Row]

  init?(header: [String], rows: [[String]]) {
    var parsed: [Row] = []
    for (index, cells) in rows.enumerated() {
      guard cells.count >= 2 else { return nil }
      let label = cells.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let valueText = cells.last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let withoutCitations = valueText.replacingOccurrences(of: #"【Web[0-9]+】"#, with: "", options: .regularExpression)
      let cleaned = withoutCitations.replacingOccurrences(of: ",", with: "")
      let match = cleaned.range(of: #"[0-9]+(?:\.[0-9]+)?"#, options: .regularExpression).map { String(cleaned[$0]) }
      guard !label.isEmpty, let text = match, let value = Double(text), value > 0 else { return nil }
      parsed.append(Row(id: index, label: label, valueText: valueText, value: value))
    }
    guard parsed.count >= 2 else { return nil }
    self.rows = parsed
  }
}

private struct ResearchBreakdownCard: View {
  var breakdown: ResearchBreakdown

  private var maximum: Double {
    breakdown.rows.map(\.value).max() ?? 1
  }

  var body: some View {
    VStack(spacing: MemoraSpacing.md) {
      ForEach(breakdown.rows) { row in
        HStack(spacing: MemoraSpacing.sm) {
          Text(row.label)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.page, alignment: .leading)
            .lineLimit(2)
          GeometryReader { proxy in
            ZStack(alignment: .leading) {
              Capsule().fill(MemoraPalette.selection)
              Capsule()
                .fill(MemoraPalette.textPrimary)
                .frame(width: max(8, proxy.size.width * CGFloat(row.value / maximum)))
            }
          }
          .frame(height: 8)
          Text(row.valueText)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textPrimary)
            .monospacedDigit()
            .frame(width: MemoraSpacing.page, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(row.label)、\(row.valueText)")
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.lg)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }
}
