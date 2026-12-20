import Foundation

/// The folder attributes a person can sort the Library folder list by.
enum FolderSortField: String, CaseIterable, Identifiable {
  case updated
  case created
  case name

  var id: Self { self }

  var title: String {
    switch self {
    case .updated: "更新日"
    case .created: "作成日"
    case .name: "名前"
    }
  }
}
