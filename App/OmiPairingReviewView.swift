#if DEBUG
import SwiftUI

struct OmiPairingReviewView: View {
  @State private var presentedReview: Review?

  var body: some View {
    MemoraList {
      Section {
        Button("準備中") { review(.preparing) }
        Button("探している") { review(.scanning) }
        Button("1台見つかった") {
          review(.scanFinished, devices: [.init(id: UUID(), name: "Omi", signalStrength: -48)])
        }
        Button("3台見つかった") {
          review(.scanFinished, devices: [
            .init(id: UUID(), name: "Omi A", signalStrength: -46),
            .init(id: UUID(), name: "Omi B", signalStrength: -58),
            .init(id: UUID(), name: "Omi C", signalStrength: -70)
          ])
        }
        Button("つないでいる") { review(.connecting("Omi")) }
        Button("つながった") { review(.connected("Omi")) }
        Button("見つからない") { review(.scanFinished) }
        Button("つながらない") { review(.failed("つながりませんでした")) }
        Button("Bluetoothオフ") { review(.bluetoothOff) }
        Button("許可がない") { review(.unauthorized) }
        Button("途中で切れた") { review(.lost("Omi")) }
        Button("電池が少ない") { review(.lowBattery("Omi")) }
      } footer: {
        Text("架空の状態を使います。Bluetoothの検索や接続は行いません。")
      }
    }
    .navigationTitle("外部レコーダーの状態")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(item: $presentedReview) { review in
      OmiPairingView(manager: review.manager, isReview: true)
    }
  }

  private func review(_ state: OmiPairingManager.ConnectionState,
                      devices: [OmiPairingManager.Device] = []) {
    presentedReview = Review(manager: OmiPairingManager(reviewState: state, reviewDevices: devices))
  }

  private struct Review: Identifiable {
    let id = UUID()
    var manager: OmiPairingManager
  }
}
#endif
