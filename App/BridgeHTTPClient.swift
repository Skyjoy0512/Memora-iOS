import Foundation

/// Small client for the Bridge control API. It shares the certificate pin with
/// the AI transport instead of disabling App Transport Security.
struct BridgeHTTPClient {
  var baseURL: URL
  var fingerprint: String

  func send<T: Decodable>(path: String, method: String = "GET",
                          token: String? = nil, body: [String: Any]? = nil) async throws -> T {
    let data = try await sendData(path: path, method: method, token: token, body: body)
    do {
      return try JSONDecoder().decode(T.self, from: data)
    } catch {
      throw BridgeError.invalidResponse
    }
  }

  /// Opens an authenticated SSE stream with the same certificate pin. The
  /// caller consumes `bytes.lines` and must finish/invalidate the session.
  func openEventStream(path: String, token: String) async throws
    -> (session: URLSession, bytes: URLSession.AsyncBytes, response: HTTPURLResponse) {
    let url = baseURL.appendingPathComponent(path.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    request.timeoutInterval = 60
    request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 60
    configuration.timeoutIntervalForResource = 17 * 60
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.urlCredentialStorage = nil
    configuration.urlCache = nil
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    let session: URLSession
    if url.scheme == "https", !fingerprint.isEmpty {
      session = URLSession(configuration: configuration,
                           delegate: BridgeTrustDelegate(expected: fingerprint), delegateQueue: nil)
    } else {
      session = URLSession(configuration: configuration)
    }
    do {
      let (bytes, response) = try await session.bytes(for: request)
      guard let http = response as? HTTPURLResponse else { throw BridgeError.invalidResponse }
      guard (200..<300).contains(http.statusCode) else {
        throw BridgeError.server("Bridgeがイベントを配信できませんでした（\(http.statusCode)）。")
      }
      guard http.value(forHTTPHeaderField: "Content-Type")?.contains("text/event-stream") == true else {
        throw BridgeError.invalidResponse
      }
      return (session, bytes, http)
    } catch let error as BridgeError {
      session.finishTasksAndInvalidate()
      throw error
    } catch let error as URLError where error.code == .cancelled {
      session.finishTasksAndInvalidate()
      throw CancellationError()
    } catch let error as URLError where error.code == .serverCertificateUntrusted
      || error.code == .secureConnectionFailed {
      session.finishTasksAndInvalidate()
      throw BridgeError.certificate
    } catch let error as URLError {
      session.finishTasksAndInvalidate()
      throw BridgeError.network(error.code)
    } catch {
      session.finishTasksAndInvalidate()
      throw BridgeError.server(BridgeError.message(for: error))
    }
  }

  func sendData(path: String, method: String = "GET",
                token: String? = nil, body: [String: Any]? = nil) async throws -> Data {
    let url = baseURL.appendingPathComponent(path.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
    var request = URLRequest(url: url)
    request.httpMethod = method
    request.timeoutInterval = 60
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
    if let body {
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
      request.httpBody = try JSONSerialization.data(withJSONObject: body)
    }
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 60
    configuration.timeoutIntervalForResource = 90
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.urlCredentialStorage = nil
    configuration.urlCache = nil
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    let session: URLSession
    if url.scheme == "https", !fingerprint.isEmpty {
      session = URLSession(configuration: configuration,
                           delegate: BridgeTrustDelegate(expected: fingerprint), delegateQueue: nil)
    } else {
      session = URLSession(configuration: configuration)
    }
    defer { session.finishTasksAndInvalidate() }
    do {
      let (data, response) = try await session.data(for: request)
      guard let http = response as? HTTPURLResponse else { throw BridgeError.invalidResponse }
      guard (200..<300).contains(http.statusCode) else {
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = object["message"] as? String ?? object["error"] as? String {
          throw BridgeError.server(message)
        }
        throw BridgeError.server("Bridgeがリクエストを処理できませんでした（\(http.statusCode)）。")
      }
      guard data.count <= 4 * 1024 * 1024 else { throw BridgeError.invalidResponse }
      return data
    } catch let error as BridgeError {
      throw error
    } catch let error as URLError where error.code == .cancelled {
      throw CancellationError()
    } catch let error as URLError where error.code == .serverCertificateUntrusted
      || error.code == .secureConnectionFailed {
      throw BridgeError.certificate
    } catch let error as URLError {
      throw BridgeError.network(error.code)
    } catch {
      throw BridgeError.server(BridgeError.message(for: error))
    }
  }
}
