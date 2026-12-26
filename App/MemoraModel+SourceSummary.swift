import Foundation

extension MemoraModel {
  func summarizeProjectSource(_ id: UUID, retry: Bool = false) async {
    guard var context = ProjectSourcePreparationContext(id, in: self), context.source.canProvideText,
          let reference = context.source.extractedTextReference,
          !projectSourceProcessingIDs.contains(id) else { return }
    if !retry, (context.source.summaryAttemptTextReference ?? context.source.summaryTextReference) == reference,
       context.source.summaryStatus != nil { return }
    let options = context.source.summaryOptions ?? SourceSummaryOptions()
    if let reason = sourceSummaryBlockedReason(id: id, options: options, includesBusyState: false) {
      context.source.summaryStatus = .unavailable
      context.source.summaryAttemptTextReference = reference
      context.source.summaryError = reason
      _ = storeProjectSource(context.source)
      return
    }
    guard let resolution = sourceSummaryResolution(for: options) else { return }
    let configuration = (engine: resolution.engine, llm: resolution.llm)
    let identity = summaryConfigurationIdentity
    let effective = AIEngineService.effectiveEngine(configuration.engine)
    let cloud = effective == .cloud || effective == .memora
    projectSourceProcessingIDs.insert(id)
    defer { projectSourceProcessingIDs.remove(id); recoverInterruptedProjectSources() }
    let operationConfiguration = [resolution.engine.rawValue, resolution.llm.modelID,
      resolution.llm.baseURL.absoluteString, options.templateID ?? ""].joined(separator: "|")
    let resumableOperation = context.source.summaryStatus == .failed
      && context.source.summaryOperationID != nil
      && context.source.summaryAttemptTextReference == reference
      && context.source.summaryOperationConfiguration == operationConfiguration
    let operationID = resumableOperation ? context.source.summaryOperationID! : UUID()
    BridgeCancellationRegistry.shared.clear(operationID: operationID.uuidString)
    context.source.summaryStatus = .processing
    context.source.summaryAttemptTextReference = reference
    context.source.summaryOperationID = operationID
    context.source.summaryOperationConfiguration = operationConfiguration
    context.source.summaryError = nil
    guard storeProjectSource(context.source) else { return }
    do {
      let blocks = try await ProjectSourceTextReader.readAsync(reference)
      guard context.isCurrent(in: self), summaryConfigurationIdentity == identity,
            sourceSummaryResolution(for: options) == resolution else { return }
      guard blocks.contains(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
        context.source.summaryStatus = .failed
        context.source.summaryError = "要約できる本文がありません。元の資料を確認してください。"
        _ = storeProjectSource(context.source)
        return
      }
      let mode: SummaryMode
      switch context.source.kind {
      case .web, .pdf, .document, .note:
        mode = SummaryModeClassifier.classify(text: blocks.map(\.text).joined(separator: "\n"),
          hasURL: context.source.originalURL != nil)
      case .audio, .video, .youtube, .image:
        mode = .unknown
      }
      let timed = blocks.contains { $0.time != nil }
      let segments = blocks.enumerated().map { index, block in
        TranscriptSegment(id: MeetingSummaryInput.sourceSegmentID(sourceID: id, index: index), speaker: block.page.map { "ページ\($0)" } ?? "原文",
          speakerIsCertain: false, timestamp: block.time ?? 0, text: block.text)
      }
      var input = MeetingSummaryInput(title: context.source.title, date: context.source.createdAt,
        duration: timed ? (blocks.compactMap(\.time).max() ?? 0) + 1 : 0,
        participantNames: [], transcript: segments, template: resolution.template,
        preferences: resolution.preferences)
      input.artifactScope = cloud ? summaryArtifactScope(ownerID: id, privacy: context.source.privacy, llm: configuration.llm, projectID: context.source.projectID) : nil
      input.operationID = operationID.uuidString
      let sourceContext = [context.source.originalURL?.absoluteString,
        context.source.textCoverage == .complete ? "抽出本文を参照。" : "一部の文字を参照。未取得部分を読んだと表現しない。",
        context.source.errorInformation].compactMap { $0 }.joined(separator: "\n")
      let usesAdaptiveTemplate = options.templateID == nil
        || options.templateID == SummaryTemplateChoice.adaptive.id
      if mode == .article, usesAdaptiveTemplate {
        input.sourceContext = [sourceContext, "記事の構成: 見出しと段落のまとまりを原文の順に整理する。"]
          .filter { !$0.isEmpty }.joined(separator: "\n")
      } else {
        input.sourceContext = sourceContext
      }
      let snapshot = context
      let result = await MeetingSummarizer.summarize(input, engine: configuration.engine, llm: configuration.llm,
        authorize: { [weak self] in
          guard let self else { return false }
          return snapshot.isCurrent(in: self) && self.summaryConfigurationIdentity == identity &&
            self.sourceSummaryResolution(for: options) == resolution &&
            (!cloud || RecordAccessPolicy.allows(snapshot.source.privacy, purpose: .cloudAI))
        }, progress: { _ in })
      guard context.isCurrent(in: self), summaryConfigurationIdentity == identity,
            sourceSummaryResolution(for: options) == resolution else { return }
      switch result {
      case .success(let value):
        if let previous = context.source.summary, !previous.isEmpty, previous != value.markdown {
          context.source.summaryHistory = Array(((context.source.summaryHistory ?? []) + [previous]).suffix(3))
        }
        context.source.summary = value.markdown
        context.source.summaryKnowledge = value.knowledge
        context.source.summaryTextReference = reference
        context.source.summaryModeID = mode == .unknown ? nil : mode.rawValue
        context.source.summaryStatus = .ready
        context.source.summaryUpdatedAt = .now
        context.source.updatedAt = .now
        context.source.summaryError = nil
        context.source.summaryOperationID = nil
        context.source.summaryOperationConfiguration = nil
      case .failure(let failure):
        context.source.summaryStatus = .failed
        context.source.summaryError = failure.message
        context.source.summaryOperationID = nil
        context.source.summaryOperationConfiguration = nil
      }
      _ = storeProjectSource(context.source)
    } catch {
      guard context.isCurrent(in: self, allowsCancellation: true) else { return }
      // A cancelled task leaves the persisted processing state to recovery,
      // which keeps the operation identity for one safe resume attempt.
      if Task.isCancelled { return }
      context.source.summaryStatus = .failed
      context.source.summaryOperationID = nil
      context.source.summaryOperationConfiguration = nil
      context.source.summaryError = "要約できませんでした。元の文は残っています。もう一度お試しください。"
      _ = storeProjectSource(context.source)
    }
  }
}
