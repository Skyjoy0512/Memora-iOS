import SwiftUI
import UIKit

struct ProjectSourceThumbnail: View {
  var thumbnailReference: String?
  var icon: MemoraIcon
  var serviceAssetName: String?
  var fileKind: MemoraFileKind?
  var size: CGFloat = 32
  var iconSize: CGFloat = 17
  @State private var image: UIImage?

  init(source: ProjectSource, size: CGFloat = 32, iconSize: CGFloat = 17) {
    self.thumbnailReference = source.thumbnailReference
    self.icon = source.icon
    self.serviceAssetName = source.service?.assetName
    self.fileKind = source.fileKind
    self.size = size
    self.iconSize = iconSize
  }

  init(thumbnailReference: String?, icon: MemoraIcon, serviceAssetName: String?,
       size: CGFloat = 32, iconSize: CGFloat = 17) {
    self.thumbnailReference = thumbnailReference
    self.icon = icon
    self.serviceAssetName = serviceAssetName
    self.size = size
    self.iconSize = iconSize
  }

  var body: some View {
    Group {
      if let image {
        Image(uiImage: image).resizable().scaledToFill()
          .frame(width: size, height: size).clipped()
          .clipShape(RoundedRectangle(cornerRadius: size >= 32 ? MemoraRadius.field : MemoraRadius.small, style: .continuous))
      } else if size >= 32 {
        MemoraFileTile(kind: fileKind, icon: icon,
          serviceAssetName: thumbnailReference == nil ? serviceAssetName : nil, size: size)
      } else if thumbnailReference == nil, let serviceAssetName {
        // Official logos keep their colours and aspect ratio; only sources
        // without a saved thumbnail show them in place of the Lucide glyph.
        Image(serviceAssetName)
          .renderingMode(.original)
          .resizable()
          .scaledToFit()
          .frame(width: size * 0.78, height: size * 0.78)
          .frame(width: size, height: size)
      } else if let fileKind {
        MemoraFileIcon(kind: fileKind, size: size)
      } else {
        Image(icon: icon, size: iconSize).foregroundStyle(MemoraPalette.textSecondary)
          .frame(width: size, height: size)
      }
    }
    .accessibilityHidden(true)
    .task(id: thumbnailReference) {
      image = nil
      guard let name = thumbnailReference else { return }
      let decoded = await MediaImageCache.sourceThumbnail(named: name, maxPixelSize: 96)
      guard !Task.isCancelled else { return }
      image = decoded
    }
  }
}
