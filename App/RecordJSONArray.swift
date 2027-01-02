import Foundation

/// Splits a stored collection array into record-sized JSON slices without
/// decoding the model type. Keeping each slice's exact bytes preserves fields
/// a build does not know about when the archive is first created.
enum RecordJSONArray {
  struct Entry: Equatable {
    var id: UUID
    var payload: Data
  }

  private struct IDOnly: Decodable { var id: UUID }

  enum Failure: Error { case malformed }

  static func objectRanges(in source: Data) throws -> [Range<Int>] {
    try source.withUnsafeBytes { bytes in
      var cursor = 0
      var ranges: [Range<Int>] = []
      func space() {
        while cursor < bytes.count && [UInt8(0x20), 0x09, 0x0A, 0x0D].contains(bytes[cursor]) { cursor += 1 }
      }
      func take(_ byte: UInt8) -> Bool {
        guard cursor < bytes.count, bytes[cursor] == byte else { return false }
        cursor += 1
        return true
      }
      space()
      guard take(0x5B) else { throw Failure.malformed }
      space()
      if !take(0x5D) {
        while true {
          let start = cursor
          guard take(0x7B), ranges.count < 100_000 else { throw Failure.malformed }
          var closing: [UInt8] = [0x7D]
          var quoted = false
          var escaped = false
          while !closing.isEmpty {
            guard cursor < bytes.count, closing.count <= 512 else { throw Failure.malformed }
            let byte = bytes[cursor]
            cursor += 1
            if quoted {
              if escaped { escaped = false }
              else if byte == 0x5C { escaped = true }
              else if byte == 0x22 { quoted = false }
            } else {
              switch byte {
              case 0x22: quoted = true
              case 0x7B: closing.append(0x7D)
              case 0x5B: closing.append(0x5D)
              case 0x7D, 0x5D:
                guard closing.removeLast() == byte else { throw Failure.malformed }
              default: break
              }
            }
          }
          ranges.append(start..<cursor)
          space()
          if take(0x5D) { break }
          guard take(0x2C) else { throw Failure.malformed }
          space()
        }
      }
      space()
      guard cursor == bytes.count else { throw Failure.malformed }
      return ranges
    }
  }

  static func entries(in data: Data) throws -> [Entry] {
    let decoder = JSONDecoder()
    var seen: [UUID: Set<Data>] = [:]
    var entries: [Entry] = []
    for range in try objectRanges(in: data) {
      let payload = data.subdata(in: range)
      guard let id = (try? decoder.decode(IDOnly.self, from: payload))?.id else {
        throw Failure.malformed
      }
      let content = canonicalContent(payload)
      if var contents = seen[id] {
        // The same record written twice is kept once. Different content under
        // one ID is kept as its own record with a new ID, so nothing is lost
        // and every stored row still has a unique identity.
        if contents.contains(content) { continue }
        let newID = UUID()
        guard let rewritten = replacingID(in: payload, with: newID) else {
          throw Failure.malformed
        }
        contents.insert(content)
        seen[id] = contents
        entries.append(Entry(id: newID, payload: rewritten))
        continue
      }
      seen[id] = [content]
      entries.append(Entry(id: id, payload: payload))
    }
    return entries
  }

  private static func canonicalContent(_ payload: Data) -> Data {
    guard var object = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else {
      return canonical(payload) ?? payload
    }
    object.removeValue(forKey: "id")
    return (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]))
      ?? canonical(payload) ?? payload
  }

  private static func replacingID(in payload: Data, with id: UUID) -> Data? {
    guard var object = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else {
      return nil
    }
    object["id"] = id.uuidString
    return try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
  }

  static func collectionData(_ entries: [Entry]) -> Data {
    var data = Data("[".utf8)
    for (index, entry) in entries.enumerated() {
      if index > 0 { data.append(0x2C) }
      data.append(entry.payload)
    }
    data.append(0x5D)
    return data
  }

  static func id(in payload: Data) -> UUID? {
    (try? JSONDecoder().decode(IDOnly.self, from: payload))?.id
  }

  static func canonical(_ payload: Data) -> Data? {
    guard let object = try? JSONSerialization.jsonObject(with: payload, options: [.fragmentsAllowed]) else {
      return nil
    }
    return try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
  }

  static func equivalent(_ lhs: Data, _ rhs: Data) -> Bool {
    if lhs == rhs { return true }
    guard let left = canonical(lhs), let right = canonical(rhs) else { return false }
    return left == right
  }
}
