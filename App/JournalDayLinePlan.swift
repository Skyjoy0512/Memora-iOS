import Foundation

/// Builds the pen's choreography for one day line. Talk stretches loop, quiet
/// stretches stay calm, movement waves, and what is still ahead stays dotted.
enum JournalDayLinePlan {
  struct TimedTalk {
    var id: String
    var title: String
    var time: String
    var startHour: CGFloat
    var endHour: CGFloat
    var tone: MemoraTone? = nil
  }

  struct Plan {
    var segments: [MemoraDayLine.Segment]
    var spots: [JournalLineSpot]
  }

  /// A line placed on the clock between `startHour` and `endHour`.
  static func timed(
    talks: [TimedTalk],
    startHour: CGFloat = 8,
    endHour: CGFloat = 20,
    totalLength: CGFloat,
    loop: CGFloat,
    lineWidth: CGFloat = 2.5,
    nextFromHour: CGFloat? = nil,
    minimumTalkShare: CGFloat = 0.12
  ) -> Plan {
    let window = max(endHour - startHour, 1)
    let clampedTalks: [TimedTalk] = talks.map { talk in
      var copy = talk
      let start: CGFloat = min(endHour, max(startHour, talk.startHour))
      let end: CGFloat = min(endHour, max(start, talk.endHour))
      copy.startHour = start
      copy.endHour = end
      return copy
    }
    let items = clampedTalks
      .filter { $0.endHour > $0.startHour }
      .sorted { $0.startHour == $1.startHour ? $0.id < $1.id : $0.startHour < $1.startHour }

    var pieces: [(kind: MemoraDayLine.Segment.Kind, weight: CGFloat, spot: JournalLineSpot?, tone: MemoraTone?)] = []
    var cursor = startHour
    let nextHour = nextFromHour.map { min(endHour, max(startHour, $0)) }
    let minimumWeight = minimumTalkShare * window

    func appendGap(_ from: CGFloat, _ to: CGFloat) {
      guard to > from else { return }
      if let nextHour, nextHour > from, nextHour < to {
        pieces.append((.quiet, nextHour - from, nil, nil))
        pieces.append((.next, to - nextHour, nil, nil))
      } else if let nextHour, from >= nextHour {
        pieces.append((.next, to - from, nil, nil))
      } else {
        pieces.append((.quiet, to - from, nil, nil))
      }
    }

    for talk in items {
      let start = max(cursor, talk.startHour)
      guard talk.endHour > start else { continue }
      appendGap(cursor, start)
      let duration = talk.endHour - start
      let kind: MemoraDayLine.Segment.Kind
      let weight: CGFloat
      if let nextHour, start >= nextHour {
        kind = .next
        weight = duration
      } else {
        kind = .talk
        weight = max(duration, minimumWeight)
      }
      pieces.append((kind, weight, JournalLineSpot(id: talk.id, title: talk.title, time: talk.time, center: 0), talk.tone))
      cursor = talk.endHour
    }
    appendGap(cursor, endHour)

    let total = pieces.reduce(CGFloat.zero) { $0 + $1.weight }
    guard total > 0 else {
      return Plan(segments: [.init(kind: .quiet, length: totalLength)], spots: [])
    }
    var run = CGFloat.zero
    var segments: [MemoraDayLine.Segment] = []
    var spots: [JournalLineSpot] = []
    for piece in pieces {
      let length = piece.weight / total * totalLength
      if length > 0 {
        let kind = piece.kind
        segments.append(.init(
          kind: kind,
          length: max(length, lineWidth * 2),
          loop: kind == .talk ? max(loop, lineWidth) : 0,
          tone: kind == .talk ? piece.tone : nil
        ))
      }
      if var spot = piece.spot {
        spot.center = (run + piece.weight / 2) / total
        spots.append(spot)
      }
      run += piece.weight
    }
    return Plan(segments: normalized(segments, totalLength: totalLength, lineWidth: lineWidth), spots: spots)
  }

  /// A tiny line for the week strip or the month grid.
  static func mini(talkHours: [(start: CGFloat, end: CGFloat)], length: CGFloat = 32, loop: CGFloat = 4.5) -> [MemoraDayLine.Segment] {
    let talks = talkHours.map {
      TimedTalk(id: "mini", title: "", time: "", startHour: $0.start, endHour: $0.end)
    }
    return timed(talks: talks, startHour: 0, endHour: 24, totalLength: length,
                 loop: loop, lineWidth: 1.6, minimumTalkShare: 0.34).segments
  }

  static func mini(talkDurations: [TimeInterval], length: CGFloat = 32, loop: CGFloat = 4.5) -> [MemoraDayLine.Segment] {
    guard !talkDurations.isEmpty else {
      return [.init(kind: .quiet, length: length)]
    }
    let count = min(talkDurations.count, 4)
    let each = length / CGFloat(count + 1)
    var segments: [MemoraDayLine.Segment] = []
    for _ in 0..<count {
      segments.append(.init(kind: .quiet, length: each * 0.45))
      segments.append(.init(kind: .talk, length: each * 0.55, loop: loop))
    }
    segments.append(.init(kind: .quiet, length: each * 0.45))
    return normalized(segments, totalLength: length, lineWidth: 1.6)
  }

  /// A full-width line for one week day. The reading runs across 24 hours and
  /// loops where a recording exists, so rows stay comparable.
  static func weekDay(talks: [TimedTalk], length: CGFloat = 270, loop: CGFloat = 7.5) -> Plan {
    timed(talks: talks, startHour: 0, endHour: 24, totalLength: length,
          loop: loop, lineWidth: 2.2, minimumTalkShare: 0.19)
  }

  /// The day line running down the page beside the stacked cards.
  static func stacked(
    items: [JournalTimelineItem],
    day: Date,
    now: Date,
    targetLength: CGFloat,
    loop: CGFloat = 10.5,
    lineWidth: CGFloat = 2.5,
    calendar: Calendar = .current,
    tone: (UUID) -> MemoraTone? = { _ in nil }
  ) -> Plan {
    let dayStart = calendar.startOfDay(for: day)
    let today = calendar.startOfDay(for: now)
    let futureDay = dayStart > today
    var pieces: [(kind: MemoraDayLine.Segment.Kind, weight: CGFloat, spot: JournalLineSpot?, tone: MemoraTone?)] = []
    var isAfterNow = futureDay
    var didPlaceNow = false

    func appendSpacing() {
      guard !pieces.isEmpty else { return }
      pieces.append((isAfterNow ? .next : .quiet, 14, nil, nil))
    }

    for item in items {
      switch item {
      case .nowMarker:
        appendSpacing()
        pieces.append((.next, 30, nil, nil))
        isAfterNow = true
        didPlaceNow = true
      case .record(let meeting):
        appendSpacing()
        let weight = talkWeight(meeting.duration)
        let time = clock(meeting.createdAt)
        let spot = JournalLineSpot(id: item.id, title: meeting.displayTitle, time: time, center: 0)
        pieces.append((isAfterNow ? .next : .talk, weight, isAfterNow ? nil : spot, tone(meeting.id)))
      case .calendarEvent(let event):
        appendSpacing()
        let date = max(event.start, dayStart)
        let end = min(event.end, calendar.date(byAdding: .day, value: 1, to: dayStart) ?? event.end)
        let duration = max(0, end.timeIntervalSince(date))
        if let meetingID = event.meetingID, !event.isAllDay {
          let time = clock(date)
          let spot = JournalLineSpot(id: item.id, title: event.title, time: time, center: 0)
          pieces.append((isAfterNow ? .next : .talk, talkWeight(duration), isAfterNow ? nil : spot, tone(meetingID)))
        } else {
          pieces.append((isAfterNow ? .next : .quiet, event.isAllDay ? 36 : 50, nil, nil))
        }
      case .entry(let entry):
        appendSpacing()
        if let meetingID = entry.meetingID, !futureDay {
          let time = clock(entry.occurredAt)
          let spot = JournalLineSpot(id: item.id, title: entry.title, time: time, center: 0)
          pieces.append((isAfterNow ? .next : .talk, 68, isAfterNow ? nil : spot, tone(meetingID)))
        } else {
          let weight: CGFloat = entry.kind == .location ? 48 : 54
          pieces.append((isAfterNow ? .next : .quiet, weight, nil, nil))
        }
      case .movement:
        appendSpacing()
        pieces.append((isAfterNow ? .next : .move, 56, nil, nil))
      case .completedTask:
        appendSpacing()
        pieces.append((isAfterNow ? .next : .quiet, 44, nil, nil))
      }
    }

    if !didPlaceNow, !futureDay, calendar.isDate(day, inSameDayAs: now) {
      pieces.append((.next, 24, nil, nil))
    }

    let total = pieces.reduce(CGFloat.zero) { $0 + $1.weight }
    guard total > 0, targetLength > 0 else {
      return Plan(segments: [.init(kind: .quiet, length: max(targetLength, 1))], spots: [])
    }
    var run = CGFloat.zero
    var segments: [MemoraDayLine.Segment] = []
    var spots: [JournalLineSpot] = []
    for piece in pieces {
      let length = piece.weight / total * targetLength
      if length > 0 {
        let kind = piece.kind
        segments.append(.init(
          kind: kind,
          length: max(length, lineWidth * 2),
          loop: kind == .talk ? loop : 0,
          tone: kind == .talk ? piece.tone : nil
        ))
      }
      if var spot = piece.spot {
        spot.center = (run + piece.weight / 2) / total
        spots.append(spot)
      }
      run += piece.weight
    }
    return Plan(segments: normalized(segments, totalLength: targetLength, lineWidth: lineWidth), spots: spots)
  }

  /// Keeps the drawn line equal to the frame it sits in.
  private static func normalized(_ segments: [MemoraDayLine.Segment], totalLength: CGFloat, lineWidth: CGFloat) -> [MemoraDayLine.Segment] {
    let minimum = max(lineWidth * 2, 1)
    let rawTotal = segments.reduce(CGFloat.zero) { $0 + max($1.length, minimum) }
    guard rawTotal > totalLength, totalLength > 0 else {
      let diff = totalLength - rawTotal
      if abs(diff) > 0.5, !segments.isEmpty {
        var copy = segments
        let last = copy.removeLast()
        copy.append(.init(kind: last.kind, length: max(minimum, last.length + diff), loop: last.loop,
                          tone: last.tone))
        return copy
      }
      return segments
    }
    let scale = totalLength / rawTotal
    return segments.map {
      .init(kind: $0.kind, length: max(minimum, $0.length * scale), loop: $0.loop, tone: $0.tone)
    }
  }

  private static func talkWeight(_ duration: TimeInterval) -> CGFloat {
    let minutes = max(1, duration / 60)
    return min(128, max(58, CGFloat(minutes) * 2.6))
  }

  static func clock(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ja_JP")))
  }

  static func hour(_ date: Date, calendar: Calendar = .current) -> CGFloat {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return CGFloat(parts.hour ?? 0) + CGFloat(parts.minute ?? 0) / 60
  }
}
