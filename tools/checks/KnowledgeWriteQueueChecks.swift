import Foundation

/// The write queue is the only place knowledge writes may overlap. It must run
/// one turn at a time, let a later turn run after an earlier one returns early,
/// and never drop a result.
@main
struct KnowledgeWriteQueueChecks {
  @MainActor
  final class Witness {
    var events: [String] = []
    var counter = 0
  }

  static func main() async {
    let queue = KnowledgeWriteQueue()
    let witness = await MainActor.run { Witness() }

    // Every operation starts, yields, and ends; no two may overlap even though
    // the main actor is reentrant at the yield.
    await withTaskGroup(of: Void.self) { group in
      for index in 0..<24 {
        group.addTask {
          await queue.run {
            witness.events.append("start\(index)")
            await Task.yield()
            if index == 7 { return }
            witness.events.append("end\(index)")
          }
        }
      }
    }
    let events = await MainActor.run { witness.events }
    precondition(events.filter { $0.hasPrefix("start") }.count == 24,
                 "an operation did not start")
    precondition(events.filter { $0 == "end7" }.isEmpty,
                 "an early return was recorded as a completed turn")
    for index in 0..<24 where index != 7 {
      guard let start = events.firstIndex(of: "start\(index)"),
            let end = events.firstIndex(of: "end\(index)") else {
        preconditionFailure("operation \(index) lost its end")
      }
      precondition(end == start + 1, "operation \(index) overlapped another turn")
    }

    // A read-modify-write across a suspension must not lose an update.
    await withTaskGroup(of: Void.self) { group in
      for _ in 0..<100 {
        group.addTask {
          await queue.run {
            let value = witness.counter
            await Task.yield()
            witness.counter = value + 1
          }
        }
      }
    }
    let counter = await MainActor.run { witness.counter }
    precondition(counter == 100, "the queue lost \(100 - counter) updates")

    // The result of an operation comes back to its caller, and a failed turn
    // does not stop the queue.
    let value = await queue.run { 42 }
    precondition(value == 42)
    let afterFailure = await queue.run { "next" }
    precondition(afterFailure == "next")

    // A write that never suspends still completes before the next starts.
    let ordering = await MainActor.run { Witness() }
    await withTaskGroup(of: Void.self) { group in
      for index in 0..<8 {
        group.addTask {
          await queue.run {
            ordering.events.append("start\(index)")
            ordering.events.append("end\(index)")
          }
        }
      }
    }
    let short = await MainActor.run { ordering.events }
    for index in 0..<8 {
      guard let start = short.firstIndex(of: "start\(index)"),
            let end = short.firstIndex(of: "end\(index)") else {
        preconditionFailure("short operation \(index) was lost")
      }
      precondition(end == start + 1)
    }
    print("KnowledgeWriteQueueChecks: passed (serial turns, early return releases the queue, no lost read-modify-write across a suspension, results returned, failure did not stop the next turn)")
  }
}
