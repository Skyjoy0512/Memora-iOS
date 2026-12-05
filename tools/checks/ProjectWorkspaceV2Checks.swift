import Foundation

@main
struct ProjectWorkspaceV2Checks {
  static func main() throws {
    let video = "dQw4w9WgXcQ"
    let variants = [
      "https://youtu.be/\(video)?si=tracking",
      "https://m.youtube.com/watch?v=\(video)&utm_source=share",
      "https://www.youtube.com/shorts/\(video)",
      "https://youtube.com/embed/\(video)"
    ]
    let links = try variants.map(ProjectSourceURL.normalized)
    precondition(Set(links.map(\.url)).count == 1)
    precondition(links.allSatisfy { $0.kind == .youtube && $0.youtubeID == video })
    let web = try ProjectSourceURL.normalized("  https://EXAMPLE.com:443/article?b=2&utm_source=x&a=1#part  ")
    precondition(web.url.absoluteString == "https://example.com/article?a=1&b=2")
    for input in ["file:///etc/passwd", "javascript:alert(1)", "http://example.com", "https://user:pass@example.com",
                  "https://localhost", "https://service.local", "https://127.0.0.1", "https://[::1]",
                  "https://2130706433", "https://0x7f000001", "https://127.1", "https://example.com:8443",
                  "https://youtube.com/watch?v=bad", "https://youtu.be/"] {
      do { _ = try ProjectSourceURL.normalized(input); preconditionFailure("Accepted unsafe link") }
      catch is ProjectSourceURL.InvalidLink {}
    }
    let projectID = UUID()
    let source = ProjectSource(projectID: projectID, kind: .web, title: "記事", originalURL: web.url)
    let decoded = try JSONDecoder().decode(ProjectSource.self, from: JSONEncoder().encode(source))
    precondition(decoded == source && !decoded.canProvideText)
    precondition(!RecordAccessPolicy.allows(decoded.privacy, purpose: .cloudAI))
    var ready = source
    ready.processingStatus = .ready
    ready.extractedTextReference = "evidence.txt"
    precondition(ready.canProvideText)
    let citation = ProjectCitation(target: .source(source.id), title: source.title, excerpt: "実際の本文", page: 2)
    let answer = ProjectChatTurn(role: .assistant, text: "回答", citations: [citation])
    let thread = ProjectChatThread(projectID: projectID, title: "旅行", messages: [answer])
    let restored = try JSONDecoder().decode(ProjectChatThread.self, from: JSONEncoder().encode(thread))
    precondition(restored == thread && restored.projectID == projectID)
    var detached = thread
    detached.projectID = nil
    precondition(detached.messages == thread.messages && detached.id == thread.id)

    // Multiple local project references stay on the same physical source.
    let linkedProjectID = UUID()
    let otherLinkedProjectID = UUID()
    var linked = source
    linked.additionalProjectIDs = [linkedProjectID, otherLinkedProjectID]
    let linkedDecoded = try JSONDecoder().decode(ProjectSource.self, from: JSONEncoder().encode(linked))
    precondition(linkedDecoded == linked && linkedDecoded.id == source.id)
    precondition(linkedDecoded.projectID == projectID)
    precondition(linkedDecoded.additionalProjectIDs == [linkedProjectID, otherLinkedProjectID])
    precondition(linkedDecoded.referencesProject(projectID))
    precondition(linkedDecoded.referencesProject(linkedProjectID))
    precondition(!linkedDecoded.referencesProject(UUID()))
    precondition(linkedDecoded.hasSameReadableEvidence(as: linked))
    precondition(!linkedDecoded.hasSameReadableEvidence(as: source))

    // A record written before additionalProjectIDs existed still decodes with
    // its original identity, owner and project reference.
    var legacyJSON = try JSONSerialization.jsonObject(with: JSONEncoder().encode(source)) as? [String: Any] ?? [:]
    legacyJSON.removeValue(forKey: "additionalProjectIDs")
    let legacy = try JSONDecoder().decode(ProjectSource.self,
      from: JSONSerialization.data(withJSONObject: legacyJSON))
    precondition(legacy.id == source.id && legacy.projectID == projectID && legacy.additionalProjectIDs == nil)
    precondition(legacy.referencesProject(projectID))

    var withoutLink = linkedDecoded
    withoutLink.removeProjectReference(linkedProjectID)
    precondition(withoutLink.additionalProjectIDs == [otherLinkedProjectID])
    precondition(withoutLink.projectID == projectID && withoutLink.id == source.id)
    precondition(!withoutLink.referencesProject(linkedProjectID))
    precondition(withoutLink.referencesProject(projectID))
    precondition(!withoutLink.hasSameReadableEvidence(as: linkedDecoded))

    var unrelatedRemoval = linkedDecoded
    unrelatedRemoval.removeProjectReference(UUID())
    precondition(unrelatedRemoval == linkedDecoded)
    precondition(unrelatedRemoval.hasSameReadableEvidence(as: linkedDecoded))

    // Removing the canonical owner never promotes a linked project.
    var withoutOwner = linkedDecoded
    withoutOwner.removeProjectReference(projectID)
    precondition(withoutOwner.projectID == nil)
    precondition(withoutOwner.additionalProjectIDs == [linkedProjectID, otherLinkedProjectID])
    precondition(withoutOwner.id == source.id)
    precondition(!withoutOwner.referencesProject(projectID))
    precondition(withoutOwner.referencesProject(linkedProjectID))
    precondition(!withoutOwner.hasSameReadableEvidence(as: linkedDecoded))

    var normalized = source
    normalized.additionalProjectIDs = []
    normalized.removeProjectReference(UUID())
    precondition(normalized.additionalProjectIDs == nil)
    precondition(normalized.hasSameReadableEvidence(as: source))

    print("ProjectWorkspaceV2Checks: passed (URL normalization, YouTube deduplication, unsafe links, source/privacy/thread/citation/multi-project codecs)")
  }
}
