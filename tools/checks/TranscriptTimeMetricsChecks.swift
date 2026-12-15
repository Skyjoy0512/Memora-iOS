import Foundation

@main
struct TranscriptTimeMetricsChecks {
  static func main() {
    precondition(MemoraFormat.duration(18) == "00:18")
    precondition(MemoraFormat.duration(3_599) == "59:59")
    precondition(MemoraFormat.duration(3_600) == "1:00:00")
    precondition(MemoraFormat.duration(36_000) == "10:00:00")
    precondition(MemoraFormat.duration(360_000) == "100:00:00")

    let short = TranscriptSegment(id: UUID(), speaker: "田中", speakerIsCertain: true, timestamp: 59, text: "")
    let atHour = TranscriptSegment(id: UUID(), speaker: "田中", speakerIsCertain: true, timestamp: 3_600, text: "")
    let endsAfterHour = TranscriptSegment(id: UUID(), speaker: "田中", speakerIsCertain: true, timestamp: 3_590,
                                          text: "", endTime: 3_600)
    precondition(!TranscriptTimeMetrics.usesExtendedColumn(duration: 3_599, segments: [short]))
    precondition(TranscriptTimeMetrics.usesExtendedColumn(duration: 3_600, segments: [short]))
    precondition(TranscriptTimeMetrics.usesExtendedColumn(duration: 0, segments: [atHour]))
    precondition(TranscriptTimeMetrics.usesExtendedColumn(duration: 0, segments: [endsAfterHour]))
    precondition(TranscriptTimeMetrics.compactColumnWidth >= 44)
    precondition(TranscriptTimeMetrics.extendedColumnWidth > TranscriptTimeMetrics.compactColumnWidth)
    print("TranscriptTimeMetricsChecks: passed (clock formats, >=1h column selection including endTime, 44pt minimum width)")
  }
}
