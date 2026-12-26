import SwiftUI
import UIKit

/// The small face beside a transcript speaker and talk-map lane. A linked
/// person's photo wins; otherwise the same pen face is used everywhere in the
/// record so two speakers never share one.
struct MeetingSpeakerFace: View {
  var name: String
  var among: [String]
  var size: CGFloat
  var photoData: Data?

  var body: some View {
    Group {
      if let photoData, let image = UIImage(data: photoData) {
        Image(uiImage: image)
          .resizable()
          .scaledToFill()
          .frame(width: size, height: size)
          .clipShape(Circle())
      } else {
        MemoraFaceView(face: MemoraFaceBook.shared.face(for: name, among: among), size: size)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}
