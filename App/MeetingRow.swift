import SwiftUI

struct MeetingRow: View {
  var meeting: Meeting
  var showsDisclosure = true
  var sharedBy: String?
  var highlightQuery = ""

  var body: some View {
    LibraryRecordRow(meeting: meeting, showsPreview: true, sharedBy: sharedBy,
                     highlightQuery: highlightQuery)
      .frame(maxWidth: .infinity, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }
}
