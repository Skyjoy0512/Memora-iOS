import CommonCrypto
import CryptoKit
import Foundation
import Security

/// Password-encrypted backup container. The header stores only the format
/// version, PBKDF2 iteration count and random salt; the rest is a stream of
/// independently authenticated AES-GCM chunks so large audio is never loaded
/// into memory at once.
enum BackupEncryption {
  static let currentVersion: UInt16 = 1
  static let iterations: UInt32 = 600_000
  static let minimumNewPasswordLength = 8
  static let saltBytes = 32
  static let keyBytes = 32
  static let chunkBytes = 1_048_576
  private static let nonceBytes = 12
  private static let tagBytes = 16
  private static let headerBytes = 8 + 2 + 4 + saltBytes
  private static let magic = Data("MEMAENC1".utf8)
  private static let indexVersion = 1
  private static let maximumIndexBytes = 16 * 1024 * 1024

  private struct Header: Equatable {
    var version: UInt16
    var iterations: UInt32
    var salt: Data
    var data: Data

    init(iterations: UInt32 = BackupEncryption.iterations, salt: Data = BackupEncryption.randomBytes(saltBytes)) {
      self.version = BackupEncryption.currentVersion
      self.iterations = iterations
      self.salt = salt
      var data = BackupEncryption.magic
      data.appendUInt16BE(version)
      data.appendUInt32BE(iterations)
      data.append(salt)
      self.data = data
    }

    init(data: Data) throws {
      guard data.count == BackupEncryption.headerBytes,
            data.prefix(8) == BackupEncryption.magic else {
        throw BackupPackage.BackupError.unreadable
      }
      let version = data.readUInt16BE(at: 8)
      let iterations = data.readUInt32BE(at: 10)
      guard version == BackupEncryption.currentVersion,
            iterations >= 1, iterations <= 10_000_000 else {
        throw BackupPackage.BackupError.unreadable
      }
      let salt = data.subdata(in: 14..<14 + BackupEncryption.saltBytes)
      guard salt.count == BackupEncryption.saltBytes else { throw BackupPackage.BackupError.unreadable }
      self.version = version
      self.iterations = iterations
      self.salt = salt
      self.data = data
    }
  }

  private struct ArchiveIndex: Codable {
    struct Entry: Codable {
      var path: String
      var size: UInt64
    }
    var version: Int
    var entries: [Entry]
  }

  static func isEncryptedPackage(_ package: URL) -> Bool {
    let file = package.appendingPathComponent(BackupPackage.encryptedFileName)
    guard let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]) else {
      return false
    }
    return values.isRegularFile == true && values.isSymbolicLink != true
  }

  static func normalizedPassword(_ password: String) -> String {
    password.precomposedStringWithCanonicalMapping
  }

  static func isAcceptableNewPassword(_ password: String) -> Bool {
    let normalized = normalizedPassword(password)
    return !normalized.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && normalized.count >= minimumNewPasswordLength
  }

  static func encryptPackage(at plaintextPackage: URL, to output: URL, password: String) throws {
    guard !normalizedPassword(password).isEmpty else { throw BackupPackage.BackupError.emptyPassword }
    try Task.checkCancellation()
    let manager = FileManager.default
    let root = plaintextPackage.standardizedFileURL
    guard let enumerator = manager.enumerator(
      at: root,
      includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey]
    ) else { throw BackupPackage.BackupError.unreadable }
    var collected: [(entry: ArchiveIndex.Entry, url: URL)] = []
    for case let item as URL in enumerator {
      try Task.checkCancellation()
      let values = try item.resourceValues(forKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey])
      guard values.isSymbolicLink != true else { throw BackupPackage.BackupError.unreadable }
      if values.isDirectory == true { continue }
      guard values.isRegularFile == true, let size = values.fileSize, size >= 0 else {
        throw BackupPackage.BackupError.unreadable
      }
      let relative = String(item.standardizedFileURL.path.dropFirst(root.path.count + 1))
      guard !relative.isEmpty else { throw BackupPackage.BackupError.unreadable }
      collected.append((ArchiveIndex.Entry(path: relative, size: UInt64(size)), item))
    }
    collected.sort { $0.entry.path < $1.entry.path }
    let entries = collected.map(\.entry)
    let byPath = Dictionary(uniqueKeysWithValues: collected.map { ($0.entry.path, $0.url) })
    let index = ArchiveIndex(version: indexVersion, entries: entries)
    let indexData = try JSONEncoder().encode(index)
    guard indexData.count <= maximumIndexBytes else { throw BackupPackage.BackupError.unreadable }

    let header = Header()
    let key = try deriveKey(password: password, salt: header.salt, iterations: header.iterations)
    manager.createFile(atPath: output.path, contents: nil)
    let handle = try FileHandle(forWritingTo: output)
    var finished = false
    defer {
      try? handle.close()
      if !finished { try? manager.removeItem(at: output) }
    }
    try handle.write(contentsOf: header.data)
    let writer = ChunkWriter(handle: handle, key: key, header: header)
    var framedIndex = Data()
    framedIndex.appendUInt32BE(UInt32(indexData.count))
    framedIndex.append(indexData)
    try writer.write(framedIndex)
    for entry in entries {
      try Task.checkCancellation()
      guard let file = byPath[entry.path] else { throw BackupPackage.BackupError.unreadable }
      let reader = try FileHandle(forReadingFrom: file)
      defer { try? reader.close() }
      var written: UInt64 = 0
      while true {
        try Task.checkCancellation()
        let bytes = try reader.read(upToCount: chunkBytes) ?? Data()
        if bytes.isEmpty { break }
        written += UInt64(bytes.count)
        guard written <= entry.size else { throw BackupPackage.BackupError.unreadable }
        try writer.write(bytes)
      }
      guard written == entry.size else { throw BackupPackage.BackupError.unreadable }
    }
    try writer.finish()
    try handle.close()
    finished = true
  }

  static func decryptPackage(at encryptedPackage: URL, to plaintextPackage: URL, password: String) throws {
    guard !normalizedPassword(password).isEmpty else { throw BackupPackage.BackupError.passwordRequired }
    try Task.checkCancellation()
    let file = encryptedPackage.appendingPathComponent(BackupPackage.encryptedFileName)
    guard let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
          values.isRegularFile == true, values.isSymbolicLink != true else {
      throw BackupPackage.BackupError.unreadable
    }
    let handle = try FileHandle(forReadingFrom: file)
    defer { try? handle.close() }
    let headerData = try readExactly(handle, count: headerBytes)
    let header = try Header(data: headerData)
    let key = try deriveKey(password: password, salt: header.salt, iterations: header.iterations)
    let stream = try ChunkReader(handle: handle, key: key, header: header)
    let framedLength = try stream.readExactly(4)
    let indexLength = Int(framedLength.readUInt32BE(at: 0))
    guard indexLength > 0, indexLength <= maximumIndexBytes else {
      throw BackupPackage.BackupError.incorrectPasswordOrCorrupt
    }
    let indexData = try stream.readExactly(indexLength)
    guard let index = try? JSONDecoder().decode(ArchiveIndex.self, from: indexData),
          index.version == indexVersion else {
      throw BackupPackage.BackupError.incorrectPasswordOrCorrupt
    }
    let manager = FileManager.default
    let root = plaintextPackage.standardizedFileURL
    do {
      try manager.createDirectory(at: root, withIntermediateDirectories: true)
      BackupSecureStorage.protectTree(at: root)
    } catch {
      throw BackupPackage.BackupError.unreadable
    }
    var seen = Set<String>()
    for entry in index.entries {
      try Task.checkCancellation()
      guard seen.insert(entry.path).inserted,
            isValidRelativePath(entry.path) else {
        throw BackupPackage.BackupError.incorrectPasswordOrCorrupt
      }
      let target = root.appendingPathComponent(entry.path)
      guard target.standardizedFileURL.path.hasPrefix(root.path + "/") else {
        throw BackupPackage.BackupError.incorrectPasswordOrCorrupt
      }
      do {
        try manager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        BackupSecureStorage.applyProtection(to: target.deletingLastPathComponent())
        BackupSecureStorage.applyBackupExclusion(to: target.deletingLastPathComponent())
        guard manager.createFile(atPath: target.path, contents: nil) else {
          throw BackupPackage.BackupError.unreadable
        }
        let writer = try FileHandle(forWritingTo: target)
        defer { try? writer.close() }
        var remaining = entry.size
        while remaining > 0 {
          try Task.checkCancellation()
          let piece = try stream.readExactly(Int(min(remaining, UInt64(chunkBytes))))
          try writer.write(contentsOf: piece)
          remaining -= UInt64(piece.count)
        }
        try writer.synchronize()
        try writer.close()
        BackupSecureStorage.applyProtection(to: target)
        BackupSecureStorage.applyBackupExclusion(to: target)
      } catch let error as BackupPackage.BackupError {
        throw error
      } catch is CancellationError {
        throw CancellationError()
      } catch {
        throw BackupPackage.BackupError.unreadable
      }
    }
    guard try stream.isAtEnd() else { throw BackupPackage.BackupError.incorrectPasswordOrCorrupt }
    BackupSecureStorage.protectTree(at: root)
  }

  private static func isValidRelativePath(_ path: String) -> Bool {
    guard !path.isEmpty, !path.hasPrefix("/"), !path.contains("\\"), !path.contains("\0") else { return false }
    let parts = path.split(separator: "/", omittingEmptySubsequences: false)
    guard !parts.isEmpty, parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }) else { return false }
    switch parts.count {
    case 1:
      return parts[0] == BackupPackage.manifestName || parts[0] == BackupPackage.knowledgeName
    case 2:
      return (parts[0] == BackupPackage.mediaFolderName || parts[0] == "workspace")
        && MediaFiles.isPlainName(String(parts[1]))
    default:
      return false
    }
  }

  private static func deriveKey(password: String, salt: Data, iterations: UInt32) throws -> SymmetricKey {
    let passwordData = Data(normalizedPassword(password).utf8)
    guard !passwordData.isEmpty, salt.count == saltBytes else {
      throw BackupPackage.BackupError.incorrectPasswordOrCorrupt
    }
    var derived = Data(count: keyBytes)
    let status = derived.withUnsafeMutableBytes { derivedBytes in
      salt.withUnsafeBytes { saltBytes in
        passwordData.withUnsafeBytes { passwordBytes in
          CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2),
            passwordBytes.bindMemory(to: Int8.self).baseAddress,
            passwordData.count,
            saltBytes.bindMemory(to: UInt8.self).baseAddress,
            salt.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
            iterations,
            derivedBytes.bindMemory(to: UInt8.self).baseAddress,
            keyBytes
          )
        }
      }
    }
    guard status == kCCSuccess else { throw BackupPackage.BackupError.unreadable }
    return SymmetricKey(data: derived)
  }

  private static func randomBytes(_ count: Int) -> Data {
    var bytes = [UInt8](repeating: 0, count: count)
    let status = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
    guard status == errSecSuccess else {
      return Data((0..<count).map { _ in UInt8.random(in: 0...255) })
    }
    return Data(bytes)
  }

  private static func readExactly(_ handle: FileHandle, count: Int) throws -> Data {
    var data = Data()
    while data.count < count {
      try Task.checkCancellation()
      let piece = try handle.read(upToCount: count - data.count) ?? Data()
      guard !piece.isEmpty else { throw BackupPackage.BackupError.incorrectPasswordOrCorrupt }
      data.append(piece)
    }
    return data
  }

  private static func associatedData(header: Header, index: UInt64, final: Bool) -> Data {
    var data = header.data
    data.appendUInt64BE(index)
    data.append(final ? 1 : 0)
    return data
  }

  private final class ChunkWriter {
    let handle: FileHandle
    let key: SymmetricKey
    let header: Header
    var index: UInt64 = 0

    init(handle: FileHandle, key: SymmetricKey, header: Header) {
      self.handle = handle
      self.key = key
      self.header = header
    }

    func write(_ data: Data) throws {
      var offset = 0
      while offset < data.count {
        try Task.checkCancellation()
        let end = min(data.count, offset + BackupEncryption.chunkBytes)
        try writeFrame(data.subdata(in: offset..<end), final: false)
        offset = end
      }
    }

    func finish() throws {
      try writeFrame(Data(), final: true)
    }

    private func writeFrame(_ plaintext: Data, final: Bool) throws {
      let nonce = try AES.GCM.Nonce(data: BackupEncryption.randomBytes(BackupEncryption.nonceBytes))
      let aad = BackupEncryption.associatedData(header: header, index: index, final: final)
      let sealed = try AES.GCM.seal(plaintext, using: key, nonce: nonce, authenticating: aad)
      var frame = Data()
      frame.append(nonce.withUnsafeBytes { Data($0) })
      frame.appendUInt32BE(UInt32(sealed.ciphertext.count + sealed.tag.count))
      frame.append(sealed.ciphertext)
      frame.append(sealed.tag)
      try handle.write(contentsOf: frame)
      index += 1
    }
  }

  private final class ChunkReader {
    let handle: FileHandle
    let key: SymmetricKey
    let header: Header
    var index: UInt64 = 0
    var finished = false
    var pending = Data()

    init(handle: FileHandle, key: SymmetricKey, header: Header) throws {
      self.handle = handle
      self.key = key
      self.header = header
    }

    func readExactly(_ count: Int) throws -> Data {
      var output = Data()
      while output.count < count {
        if pending.isEmpty {
          guard let next = try nextChunk() else {
            throw BackupPackage.BackupError.incorrectPasswordOrCorrupt
          }
          pending = next
        }
        let take = min(pending.count, count - output.count)
        output.append(pending.prefix(take))
        pending.removeFirst(take)
      }
      return output
    }

    func isAtEnd() throws -> Bool {
      if !pending.isEmpty { return false }
      return try nextChunk() == nil
    }

    func nextChunk() throws -> Data? {
      guard !finished else { return nil }
      let nonceData = try BackupEncryption.readExactly(handle, count: BackupEncryption.nonceBytes)
      let lengthData = try BackupEncryption.readExactly(handle, count: 4)
      let length = Int(lengthData.readUInt32BE(at: 0))
      guard length >= BackupEncryption.tagBytes,
            length <= BackupEncryption.chunkBytes + BackupEncryption.tagBytes else {
        throw BackupPackage.BackupError.incorrectPasswordOrCorrupt
      }
      let body = try BackupEncryption.readExactly(handle, count: length)
      let ciphertext = body.prefix(length - BackupEncryption.tagBytes)
      let tag = body.suffix(BackupEncryption.tagBytes)
      let nextIndex = index
      do {
        let nonce = try AES.GCM.Nonce(data: nonceData)
        let box = try AES.GCM.SealedBox(nonce: nonce, ciphertext: ciphertext, tag: tag)
        let plaintext = try AES.GCM.open(box, using: key,
          authenticating: BackupEncryption.associatedData(header: header, index: nextIndex, final: false))
        index += 1
        return plaintext
      } catch {
        // The last frame is authenticated with the final marker instead.
        do {
          let nonce = try AES.GCM.Nonce(data: nonceData)
          let box = try AES.GCM.SealedBox(nonce: nonce, ciphertext: ciphertext, tag: tag)
          let plaintext = try AES.GCM.open(box, using: key,
            authenticating: BackupEncryption.associatedData(header: header, index: nextIndex, final: true))
          guard plaintext.isEmpty else { throw BackupPackage.BackupError.incorrectPasswordOrCorrupt }
          let trailing = try handle.read(upToCount: 1) ?? Data()
          guard trailing.isEmpty else { throw BackupPackage.BackupError.incorrectPasswordOrCorrupt }
          finished = true
          return nil
        } catch let error as BackupPackage.BackupError {
          throw error
        } catch {
          throw BackupPackage.BackupError.incorrectPasswordOrCorrupt
        }
      }
    }
  }
}

private extension Data {
  mutating func appendUInt16BE(_ value: UInt16) {
    append(UInt8((value >> 8) & 0xff))
    append(UInt8(value & 0xff))
  }

  mutating func appendUInt32BE(_ value: UInt32) {
    append(UInt8((value >> 24) & 0xff))
    append(UInt8((value >> 16) & 0xff))
    append(UInt8((value >> 8) & 0xff))
    append(UInt8(value & 0xff))
  }

  mutating func appendUInt64BE(_ value: UInt64) {
    for shift in stride(from: 56, through: 0, by: -8) {
      append(UInt8((value >> UInt64(shift)) & 0xff))
    }
  }

  func readUInt16BE(at offset: Int) -> UInt16 {
    UInt16(self[offset]) << 8 | UInt16(self[offset + 1])
  }

  func readUInt32BE(at offset: Int) -> UInt32 {
    UInt32(self[offset]) << 24 | UInt32(self[offset + 1]) << 16
      | UInt32(self[offset + 2]) << 8 | UInt32(self[offset + 3])
  }
}
