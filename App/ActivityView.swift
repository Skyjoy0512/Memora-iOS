import SwiftUI
import UIKit

/// Presents the system share sheet for files and text.
struct ActivityView: UIViewControllerRepresentable {
  var items: [Any]
  /// Called when the sheet is finished. `completed` is true only when the
  /// person actually shared or saved something, false on cancellation.
  var onComplete: ((Bool) -> Void)?

  func makeUIViewController(context: Context) -> UIActivityViewController {
    let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
    controller.completionWithItemsHandler = { _, completed, _, _ in
      onComplete?(completed)
    }
    return controller
  }

  func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
