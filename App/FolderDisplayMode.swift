import Foundation

/// How the Library root lays out its folders. Persisted per device.
enum FolderDisplayMode: String, CaseIterable, Identifiable {
  case grid
  case list

  var id: Self { self }

  var title: String {
    switch self {
    case .grid: "グリッド"
    case .list: "リスト"
    }
  }

  var toggleTitle: String {
    switch self {
    case .grid: "リスト表示"
    case .list: "グリッド表示"
    }
  }

  var toggleIcon: MemoraIcon {
    switch self {
    case .grid: .listBulletRectangle
    case .list: .squareGrid2x2
    }
  }
}
