import SwiftUI

/// A compact monochrome cover chosen from eight geometric compositions. The
/// choice is derived only from the project's stable UUID, never from its name
/// or content. FNV-1a is used instead of `hashValue`, which is randomized per
/// launch and would change a project's cover between runs.
struct MemoraProjectCover: View {
  var projectID: UUID
  var width: CGFloat = 64
  var height: CGFloat = 36

  private static let assetNames = (1...8).map {
    String(format: "MemoraMonoCover%02d", $0)
  }

  var body: some View {
    Image(Self.assetName(for: projectID))
      .resizable()
      .aspectRatio(contentMode: .fill)
      .frame(width: width, height: height)
      .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
      }
      .accessibilityHidden(true)
  }

  static func assetName(for id: UUID) -> String {
    var hash: UInt32 = 2_166_136_261
    withUnsafeBytes(of: id.uuid) { bytes in
      for byte in bytes {
        hash = (hash ^ UInt32(byte)) &* 16_777_619
      }
    }
    return assetNames[Int(hash % UInt32(assetNames.count))]
  }
}
