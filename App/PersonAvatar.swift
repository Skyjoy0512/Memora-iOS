import SwiftUI
import UIKit

/// A round avatar for a person: their photo when set, otherwise the
/// hand-drawn face that always goes with their name. A face is not clipped to the
/// circle, because the hair is allowed to stick out of it.
struct PersonAvatar: View {
  var name: String
  var size: CGFloat = 40
  var photoData: Data? = nil
  /// Only for the one large face at the top of a person's screen.
  var isIdle = false

  var body: some View {
    Group {
      if let photoData, let image = UIImage(data: photoData) {
        Image(uiImage: image)
          .resizable()
          .scaledToFill()
          .frame(width: size, height: size)
          .clipShape(Circle())
      } else if name.isEmpty {
        Image(icon: .person, size: size * 0.5)
          .foregroundStyle(MemoraPalette.textSecondary)
      } else {
        MemoraFaceView(face: MemoraFaceBook.shared.face(for: name), size: size, isIdle: isIdle)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}
