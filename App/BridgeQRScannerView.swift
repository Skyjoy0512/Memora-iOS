import AVFoundation
import SwiftUI

struct BridgeQRCode: Decodable {
  var url: String
  var code: String
  var fingerprint: String?

  var isValidBridgeQR: Bool {
    guard url.range(of: #"^https?://[^\s/]+"#, options: [.regularExpression, .caseInsensitive]) != nil,
          code.range(of: #"^\d{8}$"#, options: .regularExpression) != nil else { return false }
    return true
  }
}

struct BridgeQRScannerView: UIViewControllerRepresentable {
  var onCode: (BridgeQRCode) -> Void

  func makeUIViewController(context: Context) -> BridgeQRScannerController {
    let controller = BridgeQRScannerController()
    controller.onCode = onCode
    return controller
  }

  func updateUIViewController(_ controller: BridgeQRScannerController, context: Context) {}

  static func dismantleUIViewController(_ controller: BridgeQRScannerController, coordinator: ()) {
    controller.stop()
  }
}

final class BridgeQRScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
  var onCode: ((BridgeQRCode) -> Void)?
  private let session = AVCaptureSession()
  private var preview: AVCaptureVideoPreviewLayer?
  private var hasDelivered = false
  private var feedbackLabel: UILabel?
  private var lastInvalidNoticeAt: Date = .distantPast

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    guard let device = AVCaptureDevice.default(for: .video),
          let input = try? AVCaptureDeviceInput(device: device),
          session.canAddInput(input) else {
      showMessage("カメラを利用できません")
      return
    }
    session.addInput(input)
    let output = AVCaptureMetadataOutput()
    guard session.canAddOutput(output) else {
      showMessage("QRコードを読み取れません")
      return
    }
    session.addOutput(output)
    output.setMetadataObjectsDelegate(self, queue: .main)
    output.metadataObjectTypes = [.qr]
    let preview = AVCaptureVideoPreviewLayer(session: session)
    preview.videoGravity = .resizeAspectFill
    preview.frame = view.bounds
    view.layer.addSublayer(preview)
    self.preview = preview
    let label = UILabel()
    label.text = "MacのMemora Bridgeに表示されたQRコードを枠内に入れてください"
    label.textColor = .white
    label.font = .preferredFont(forTextStyle: .footnote)
    label.numberOfLines = 0
    label.textAlignment = .center
    label.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(label)
    NSLayoutConstraint.activate([
      label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
      label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
      label.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -32)
    ])
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    preview?.frame = view.bounds
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    guard !session.isRunning else { return }
    DispatchQueue.global(qos: .userInitiated).async { [session] in session.startRunning() }
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    stop()
  }

  func stop() {
    guard session.isRunning else { return }
    DispatchQueue.global(qos: .userInitiated).async { [session] in session.stopRunning() }
  }

  func metadataOutput(_ output: AVCaptureMetadataOutput,
                      didOutput metadataObjects: [AVMetadataObject],
                      from connection: AVCaptureConnection) {
    guard !hasDelivered,
          let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
          let string = object.stringValue else { return }
    guard let value = string.data(using: .utf8),
          let code = try? JSONDecoder().decode(BridgeQRCode.self, from: value),
          code.isValidBridgeQR else {
      showInvalidQRMessage()
      return
    }
    hasDelivered = true
    stop()
    onCode?(code)
  }

  /// An unrelated QR code must not end scanning. Show the exact explanation
  /// briefly and keep the camera running for the Bridge code.
  private func showInvalidQRMessage() {
    let now = Date()
    guard now.timeIntervalSince(lastInvalidNoticeAt) > 1.5 else { return }
    lastInvalidNoticeAt = now
    let label = feedbackLabel ?? makeFeedbackLabel()
    feedbackLabel = label
    label.text = "MemoraのQRコードではありません"
    label.isHidden = false
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak label] in
      guard let label, Date().timeIntervalSince(self.lastInvalidNoticeAt) >= 1.7 else { return }
      label.isHidden = true
    }
  }

  private func makeFeedbackLabel() -> UILabel {
    let label = UILabel()
    label.textColor = .white
    label.font = .preferredFont(forTextStyle: .headline)
    label.numberOfLines = 0
    label.textAlignment = .center
    label.backgroundColor = UIColor.black.withAlphaComponent(0.72)
    label.layer.cornerRadius = 12
    label.layer.masksToBounds = true
    label.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(label)
    NSLayoutConstraint.activate([
      label.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
      label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
      label.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
      label.centerXAnchor.constraint(equalTo: view.centerXAnchor)
    ])
    return label
  }

  private func showMessage(_ text: String) {
    let label = UILabel()
    label.text = text
    label.textColor = .white
    label.numberOfLines = 0
    label.textAlignment = .center
    label.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(label)
    NSLayoutConstraint.activate([
      label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
      label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
    ])
  }
}
