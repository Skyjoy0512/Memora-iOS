import Foundation

@main
struct SearchResultStateChecks {
  static func main() {
    let refs = (0..<4).map { index in
      LibraryEntryRef(kind: .meeting, id: UUID(), date: Date(timeIntervalSince1970: Double(100 - index * 10)))
    }
    var state = SearchResultState<String, String>()
    precondition(state.visible(for: "予算") == nil)

    // Query A finishes local and final.
    let aLocal = [refs[0], refs[1]]
    precondition(state.publishLocal(request: "予算", refs: aLocal, entries: ["A1", "A2"]))
    precondition(state.visible(for: "予算")?.entries == ["A1", "A2"])
    precondition(state.visible(for: "予算")?.isFinal == false)
    precondition(state.visible(for: "予算案") == nil, "Another query must not see A's local rows")
    precondition(state.publishFinal(request: "予算", refs: aLocal, entries: ["A1", "A2"]))
    precondition(state.visible(for: "予算")?.isFinal == true)
    precondition(!state.publishFinal(request: "予算", refs: aLocal, entries: ["A1", "A2"]),
                 "Identical final snapshot must not publish again")

    // A -> B (local only) -> A before B's source text finishes. B's local rows
    // must never be shown as A's results.
    precondition(state.publishLocal(request: "予算案", refs: [refs[2]], entries: ["B1"]))
    precondition(state.visible(for: "予算案")?.entries == ["B1"])
    precondition(state.visible(for: "予算") == nil, "Returning to A must not show B's rows or A's stale final state")
    precondition(state.publishLocal(request: "予算", refs: [refs[1]], entries: ["A2-new"]))
    precondition(state.visible(for: "予算")?.entries == ["A2-new"])
    precondition(state.visible(for: "予算")?.isFinal == false)
    precondition(state.visible(for: "予算案") == nil)
    // Repeated local publish for the same request keeps the displayed array.
    precondition(!state.publishLocal(request: "予算", refs: [refs[1]], entries: ["A2-new"]))

    // Final publish with no new rows changes only the phase; entries stay.
    precondition(state.publishFinal(request: "予算", refs: [refs[1]], entries: ["A2-new"]))
    precondition(state.visible(for: "予算")?.entries == ["A2-new"])
    precondition(state.visible(for: "予算")?.isFinal == true)
    // A final publish with additions replaces the rows once.
    let mergedRefs = [refs[0], refs[1], refs[2]]
    precondition(state.publishFinal(request: "予算", refs: mergedRefs, entries: ["A1", "A2-new", "OCR"]))
    precondition(state.visible(for: "予算")?.entries == ["A1", "A2-new", "OCR"])
    precondition(!state.publishFinal(request: "予算", refs: mergedRefs, entries: ["A1", "A2-new", "OCR"]))

    state.clear()
    precondition(state.visible(for: "予算") == nil)
    state.clear()
    precondition(state.visible(for: "予算") == nil)

    // Ordered merge keeps the same order as a fresh full sort, including ties.
    let base = [refs[0], refs[2]]
    let additions = [refs[1], refs[3], refs[1], refs[0]]
    let merged = base.mergedNewestFirst(with: additions)
    let expected = (base + additions).reduce(into: [LibraryEntryRef]()) { result, ref in
      if !result.contains(ref) { result.append(ref) }
    }.sorted(by: LibraryEntryRef.newestFirst)
    precondition(merged == expected, "Ordered merge must match a fresh full sort and drop duplicates")
    precondition(base.mergedNewestFirst(with: []) == base)

    let sameDateA = LibraryEntryRef(kind: .meeting, id: UUID(), date: Date(timeIntervalSince1970: 50))
    let sameDateB = LibraryEntryRef(kind: .source, id: UUID(), date: Date(timeIntervalSince1970: 50))
    let ordered = ([sameDateA] + [sameDateB]).sorted(by: LibraryEntryRef.newestFirst)
    let tieBase = [sameDateA]
    let tieMerged = tieBase.mergedNewestFirst(with: [sameDateB])
    let tieExpected = ([sameDateA, sameDateB]).sorted(by: LibraryEntryRef.newestFirst)
    precondition(tieMerged == tieExpected && ordered == tieExpected)
    print("SearchResultStateChecks: passed (request-tagged snapshot hides other queries; A→B-local→A cannot show B rows; repeated local/final assignment skipped; ordered merge matches full sort incl ties; host pure-state check)")
  }
}
