import SwiftUI

struct LibraryRecordRow: View {
  var meeting: Meeting
  var showsPreview: Bool
  var reservesSelectionSpace = false
  var isSelecting = false
  var isSelected = false
  var sharedBy: String?
  var highlightQuery = ""

  var body: some View {
    NoteListRow(
      meeting: meeting,
      isSelecting: isSelecting,
      isSelected: isSelected,
      highlightQuery: highlightQuery,
      sharedBy: sharedBy
    )
    .padding(.horizontal, ProjectLayout.horizontalInset)
  }
}
