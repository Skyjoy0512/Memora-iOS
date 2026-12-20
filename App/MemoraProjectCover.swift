import SwiftUI

/// A compact monochrome cover chosen from eight geometric compositions. The
/// choice is derived only from the project's stable UUID, never from its name
/// or content. FNV-1a is used instead of `hashValue`, which is randomized per
/// launch and would change a project's cover between runs.
struct MemoraProjectCover: View {
  var projectID: UUID
  var width: CGFloat = 64
  var height: CGFloat = 36
  var coverStyle: Int? = nil

  static let styleRange = 1...8
  /// Sharing the cover corner keeps the selection outline concentric in the
  /// folder cover sheet and avoids duplicating the radius value.
  static let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
  private static let assetNames = styleRange.map {
    String(format: "MemoraMonoCover%02d", $0)
  }

  var body: some View {
    Image(Self.assetName(for: projectID, coverStyle: coverStyle))
      .resizable()
      .aspectRatio(contentMode: .fill)
      .frame(width: width, height: height)
      .clipShape(Self.shape)
      .overlay {
        Self.shape
          .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
      }
      .accessibilityHidden(true)
  }

  static func assetName(for id: UUID, coverStyle: Int? = nil) -> String {
    if let coverStyle, styleRange.contains(coverStyle) {
      return assetNames[coverStyle - 1]
    }
    var hash: UInt32 = 2_166_136_261
    withUnsafeBytes(of: id.uuid) { bytes in
      for byte in bytes {
        hash = (hash ^ UInt32(byte)) &* 16_777_619
      }
    }
    return assetNames[Int(hash % UInt32(assetNames.count))]
  }
}
