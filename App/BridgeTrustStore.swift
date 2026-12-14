import Foundation
import CryptoKit
import Security

/// The certificate pin for a local Memora Bridge. Pins are loaded before any
/// cloud request so `CloudHTTPTransport` can require the same certificate for
/// model calls made through a registered Bridge model.
final class BridgeTrustStore: @unchecked Sendable {
  static let shared = BridgeTrustStore()
  private let lock = NSLock()
  private var pins: [String: String]
  private static let defaultsKey = "memora.bridge.pins.v1"

  private init() {
    pins = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) as? [String: String] ?? [:]
  }

  func fingerprint(for host: String) -> String? {
    lock.lock(); defer { lock.unlock() }
    return pins[host.lowercased()]
  }

  func add(host: String, fingerprint: String) {
    let value = Self.normalize(fingerprint)
    guard !value.isEmpty else { return }
    lock.lock(); pins[host.lowercased()] = value; let snapshot = pins; lock.unlock()
    UserDefaults.standard.set(snapshot, forKey: Self.defaultsKey)
  }

  func remove(host: String) {
    lock.lock(); pins[host.lowercased()] = nil; let snapshot = pins; lock.unlock()
    UserDefaults.standard.set(snapshot, forKey: Self.defaultsKey)
  }

  static func normalize(_ value: String) -> String {
    value.uppercased().filter { $0.isHexDigit }
  }

  static func fingerprint(of certificate: SecCertificate) -> String {
    let data = SecCertificateCopyData(certificate) as Data
    return SHA256.hash(data: data).map { String(format: "%02X", $0) }.joined()
  }
}

/// Shared URLSession delegate for a pinned Bridge. It never follows redirects
/// and accepts only the certificate fingerprint the person paired with.
final class BridgeTrustDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
  private let expected: String

  init(expected: String) {
    self.expected = BridgeTrustStore.normalize(expected)
  }

  func urlSession(_ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void) {
    completionHandler(nil)
  }

  func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
    handle(challenge, completionHandler: completionHandler)
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
    handle(challenge, completionHandler: completionHandler)
  }

  private func handle(_ challenge: URLAuthenticationChallenge,
    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
    guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
          let trust = challenge.protectionSpace.serverTrust,
          let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
          let leaf = chain.first else {
      completionHandler(.performDefaultHandling, nil)
      return
    }
    guard !expected.isEmpty, BridgeTrustStore.fingerprint(of: leaf) == expected else {
      completionHandler(.cancelAuthenticationChallenge, nil)
      return
    }
    completionHandler(.useCredential, URLCredential(trust: trust))
  }
}
