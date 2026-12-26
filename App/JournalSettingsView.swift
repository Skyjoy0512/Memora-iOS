import SwiftUI

/// What the journal keeps. The journal lane fills this in.
struct JournalSettingsView: View {
  var body: some View {
    MemoraForm {
      Section {
        NavigationLink(value: LibraryRoute.journalArchive) { Text("これまでの記録") }
      }
    }
    .navigationTitle("ジャーナルに残すもの")
  }
}
