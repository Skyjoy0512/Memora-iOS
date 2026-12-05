import Foundation
#if canImport(Darwin)
import Darwin
#endif

/// Host fixture for the production reference-preparation orchestration.
///
/// The paired shell script extracts `performProjectSourcePreparation` verbatim
/// from App/MemoraModel+ProjectSources.swift. This file supplies the model and
/// platform services that method asks for, with a counter on every call. No
/// network, AI, files or SQLite are used.
@MainActor
final class MemoraModel {
  var sources: [UUID: ProjectSource]
  var transcriptionVocabulary: [String] = []
  private let legacyTranscriptMakesReady: Bool

  private(set) var acquireRemoteSourceCalls = 0
  private(set) var legacyTranscriptCalls = 0
  private(set) var localPreparationCalls = 0
  private(set) var youtubePreparationCalls = 0
  private(set) var youtubeMetadataCalls = 0
  private(set) var youtubeThumbnailCalls = 0
  private(set) var captionsCalls = 0
  private(set) var summaryCalls = 0

  init(_ source: ProjectSource, legacyTranscriptMakesReady: Bool = false) {
    sources = [source.id: source]
    self.legacyTranscriptMakesReady = legacyTranscriptMakesReady
  }

  func source(id: UUID) -> ProjectSource? { sources[id] }

  func acquireRemoteSource(_ id: UUID) async {
    acquireRemoteSourceCalls += 1
    guard var value = sources[id] else { return }
    value.processingStatus = .ready
    value.extractedTextReference = "acquired-\(value.kind.rawValue)-fixture.json"
    value.textCoverage = .complete
    sources[id] = value
  }

  func prepareLegacySourceTranscript(_ id: UUID) async {
    legacyTranscriptCalls += 1
    guard legacyTranscriptMakesReady, var value = sources[id] else { return }
    value.processingStatus = .ready
    value.extractedTextReference = "legacy-youtube-fixture.json"
    value.textCoverage = .complete
    sources[id] = value
  }

  func prepareProjectLocalSource(_ id: UUID,
    extract: (URL) async throws -> ProjectSourceExtractionResult
  ) async {
    localPreparationCalls += 1
    guard let value = sources[id], let reference = value.localFileReference,
          let result = try? await extract(URL(fileURLWithPath: reference)) else { return }
    var updated = value
    updated.processingStatus = result.blocks.isEmpty ? .unavailable : .ready
    if !result.blocks.isEmpty { updated.extractedTextReference = "extracted-\(id).json" }
    updated.textCoverage = result.blocks.isEmpty ? nil : result.coverage
    sources[id] = updated
  }

  func prepareProjectYouTube(_ id: UUID,
    fetchMetadata: (URL) async throws -> ProjectYouTubeMetadata.Value,
    fetchThumbnail: (URL) async throws -> Data
  ) async {
    youtubePreparationCalls += 1
    guard let value = sources[id], let url = value.originalURL else { return }
    if let metadata = try? await fetchMetadata(url) {
      youtubeMetadataCalls += 1
      var updated = value
      updated.title = metadata.title
      var values = updated.metadata ?? [:]
      values["youtubeTitle"] = metadata.title
      values["youtubeAuthor"] = metadata.author
      updated.metadata = values
      updated.processingStatus = .unavailable
      sources[id] = updated
    }
    if let thumbnail = try? await fetchThumbnail(url) {
      youtubeThumbnailCalls += 1
      var updated = sources[id] ?? value
      updated.thumbnailReference = "thumbnail-\(thumbnail.count)-fixture.jpg"
      sources[id] = updated
    }
  }

  func prepareAuthorizedYouTubeCaptions(_ id: UUID) async {
    captionsCalls += 1
  }

  func summarizeProjectSource(_ id: UUID) async {
    summaryCalls += 1
  }
}

actor SourceExtractionCache {
  static let shared = SourceExtractionCache()
  private(set) var extractionCalls = 0

  func extract(_ url: URL, vocabulary: [String] = []) async throws -> ProjectSourceExtractionResult {
    extractionCalls += 1
    return ProjectSourceExtractionResult(blocks: [ProjectSourceText(text: "抽出済み本文")])
  }

  func count() -> Int { extractionCalls }
  func reset() { extractionCalls = 0 }
}

enum ProjectSourceFiles {
  enum Failure: Error {
    case invalidFile
  }
}

enum ImageDownscale {
  struct DownscaledImage: Sendable {
    func jpegData(compressionQuality: Double) -> Data? {
      Data([0xFF, 0xD8, 0xFF, 0xD9])
    }
  }

  static func downsampled(data: Data, maxPixelSize: Int) -> DownscaledImage? {
    DownscaledImage()
  }
}

enum ProjectYouTubeMetadata {
  struct Value: Sendable {
    var title: String
    var author: String
  }

  static func fetch(_ url: URL) async throws -> Value {
    Value(title: "取得した動画タイトル", author: "取得した著者")
  }
}

enum ProjectYouTubeThumbnail {
  static func fetch(_ url: URL) async throws -> Data {
    Data([0xFF, 0xD8, 0xFF, 0xD9])
  }
}

@main
struct ReferenceSourceIntakeChecks {
  @MainActor
  static func main() async throws {
    guard CommandLine.arguments.count > 1 else { fail("missing check root argument") }
    let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    guard FileManager.default.fileExists(atPath: root.path) else {
      fail("temporary check root is missing: \(root.path)")
    }

    await expectIntake("ready Web", kind: .web, readyText: true,
      originalURL: URL(string: "https://example.test/ready"))

    await expectIntake("fresh Web", kind: .web,
      originalURL: URL(string: "https://example.test/fresh"),
      expectedAcquisitions: 1)

    await expectIntake("legacy YouTube text", kind: .youtube,
      originalURL: URL(string: "https://www.youtube.com/watch?v=abcdefghijk"),
      legacyTranscriptMakesReady: true,
      expectedLegacyTranscripts: 1)

    await expectIntake("local YouTube", kind: .youtube, localFile: true,
      originalURL: URL(string: "https://www.youtube.com/watch?v=abcdefghijk"),
      expectedLegacyTranscripts: 1,
      expectedLocalPreparations: 1,
      expectedExtractions: 1)

    let localKinds: [(String, ProjectSource.Kind)] = [
      ("local video", .video),
      ("local PDF", .pdf),
      ("local Office document", .document),
      ("local image", .image),
      ("local audio", .audio),
      ("local note", .note)
    ]
    for (label, kind) in localKinds {
      await expectIntake(label, kind: kind, localFile: true,
        expectedLocalPreparations: 1,
        expectedExtractions: 1)
    }

    await expectIntake("remote YouTube metadata", kind: .youtube,
      originalURL: URL(string: "https://www.youtube.com/watch?v=zyxwvutsrqp"),
      expectedLegacyTranscripts: 1,
      expectedYouTubePreparations: 1,
      expectedYouTubeMetadata: 1,
      expectedYouTubeThumbnails: 1,
      expectedCaptions: 1)

    print("ReferenceSourceIntakeChecks: passed (ready/fresh Web, legacy YouTube text, local YouTube/video, local PDF/Office/image/audio/note and remote YouTube metadata/captions all ran with zero summarizeProjectSource dispatches; acquisition and extraction counters matched, no network or AI)")
  }

  @MainActor
  static func expectIntake(_ label: String,
    kind: ProjectSource.Kind,
    readyText: Bool = false,
    localFile: Bool = false,
    originalURL: URL? = nil,
    legacyTranscriptMakesReady: Bool = false,
    expectedAcquisitions: Int = 0,
    expectedLegacyTranscripts: Int = 0,
    expectedLocalPreparations: Int = 0,
    expectedExtractions: Int = 0,
    expectedYouTubePreparations: Int = 0,
    expectedYouTubeMetadata: Int = 0,
    expectedYouTubeThumbnails: Int = 0,
    expectedCaptions: Int = 0
  ) async {
    await SourceExtractionCache.shared.reset()
    var source = ProjectSource(projectID: UUID(), kind: kind, title: label)
    source.originalURL = originalURL
    if readyText {
      source.processingStatus = .ready
      source.extractedTextReference = "ready-\(kind.rawValue)-fixture.json"
      source.textCoverage = .complete
    }
    if localFile {
      source.localFileReference = "\(kind.rawValue)-fixture.bin"
    }

    let model = MemoraModel(source, legacyTranscriptMakesReady: legacyTranscriptMakesReady)
    await model.performProjectSourcePreparation(source.id)
    let extractions = await SourceExtractionCache.shared.count()

    expectCount(model.summaryCalls, 0, "\(label): summarizeProjectSource")
    expectCount(model.acquireRemoteSourceCalls, expectedAcquisitions, "\(label): acquireRemoteSource")
    expectCount(model.legacyTranscriptCalls, expectedLegacyTranscripts, "\(label): prepareLegacySourceTranscript")
    expectCount(model.localPreparationCalls, expectedLocalPreparations, "\(label): prepareProjectLocalSource")
    expectCount(model.youtubePreparationCalls, expectedYouTubePreparations, "\(label): prepareProjectYouTube")
    expectCount(model.youtubeMetadataCalls, expectedYouTubeMetadata, "\(label): YouTube metadata")
    expectCount(model.youtubeThumbnailCalls, expectedYouTubeThumbnails, "\(label): YouTube thumbnail")
    expectCount(model.captionsCalls, expectedCaptions, "\(label): authorized YouTube captions")
    expectCount(extractions, expectedExtractions, "\(label): extraction")
  }

  static func expectCount(_ actual: Int, _ expected: Int, _ label: String) {
    guard actual == expected else {
      fail("\(label): expected \(expected) call(s), got \(actual)")
    }
  }

  static func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data(("ReferenceSourceIntakeChecks: FAIL: \(message)\n").utf8))
    exit(1)
  }
}
