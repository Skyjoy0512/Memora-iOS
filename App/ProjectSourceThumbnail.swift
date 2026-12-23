import SwiftUI
import UIKit

struct ProjectSourceThumbnail: View {
  var source: ProjectSource
  var size: CGFloat = 32
  var iconSize: CGFloat = 17
  @State private var image: UIImage?

  var body: some View {
    Group {
      if let image {
        Image(uiImage: image).resizable().scaledToFill()
          .frame(width: size, height: size).clipped()
          .clipShape(RoundedRectangle(cornerRadius: 4))
      } else if source.thumbnailReference == nil, let service = source.service {
        // Official logos keep their colours and aspect ratio; only sources
        // without a saved thumbnail show them in place of the Lucide glyph.
        Image(service.assetName)
          .renderingMode(.original)
          .resizable()
          .scaledToFit()
          .frame(width: size * 0.78, height: size * 0.78)
          .frame(width: size, height: size)
      } else {
        Image(icon: source.icon, size: iconSize).foregroundStyle(.secondary)
          .frame(width: size, height: size)
      }
    }
    .accessibilityHidden(true)
    .task(id: source.thumbnailReference) {
      image = nil
      guard let name = source.thumbnailReference else { return }
      let decoded = await MediaImageCache.sourceThumbnail(named: name, maxPixelSize: 96)
      guard !Task.isCancelled else { return }
      image = decoded
    }
  }
}
