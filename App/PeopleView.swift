import SwiftUI

/// Everyone in the records, most recently met first. Each opens what the
/// records hold about them.
struct PeopleView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var isManaging = false
  @State private var query = ""
  @State private var isSearching = false
  private var isSidebarRoot: Bool { model.selectedTab == .library && model.libraryPath == [.people] }

  var body: some View {
    let isAwaitingQuery = isSearching && query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let people = isAwaitingQuery ? [] : sortedPeople.filter {
      CollectionSearch.matches(query, fields: [$0.name, $0.note ?? ""])
    }

    MemoraList {
      Section {
        ForEach(people) { person in
          NavigationLink(value: LibraryRoute.person(person.id)) {
            HStack(spacing: MemoraSpacing.sm) {
              let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.sm))
                : AnyLayout(HStackLayout(alignment: .top, spacing: MemoraSpacing.md))
              layout {
                PersonAvatar(name: person.name, size: 46, photoData: person.photoData)
                VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                  Text(person.name)
                    .font(MemoraTypography.rowTitle)
                    .foregroundStyle(MemoraPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                  Text(caption(for: person))
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
              }
              MemoraDisclosureArrow()
            }
            .padding(.vertical, MemoraSpacing.xxs)
            .frame(maxWidth: .infinity, minHeight: ProjectLayout.minimumRowHeight, alignment: .leading)
            .accessibilityElement(children: .combine)
          }
          .navigationLinkIndicatorVisibility(.hidden)
          .memoraEnter()
        }
      } header: {
        if isSearching && !isAwaitingQuery && !people.isEmpty {
          Text("\(people.count)件の検索結果")
            .font(MemoraTypography.metadata)
            .textCase(nil)
        }
      }
    }
    .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
    .tracksRootTabScroll()
    .overlay(alignment: .top) {
      if isSearching && people.isEmpty {
        CollectionSearchState(title: isAwaitingQuery ? "人物を検索" : "見つかりません",
          message: isAwaitingQuery ? "名前やメモから探せます。" : "名前やメモの一部で検索してください。",
          clear: isAwaitingQuery ? nil : { query = "" })
          .accessibilityIdentifier("people.search.state")
      } else if model.people.isEmpty {
        ScrollView {
          MemoraEmptyState(illustration: .people, title: "まだ人がいません",
            message: "会議に参加した人を登録すると、話したことや約束がここにまとまります。",
            actionTitle: "人を追加", actionIcon: .personBadgePlus) { isManaging = true }
            .padding(.top, MemoraSpacing.section)
            .padding(.bottom, model.bottomContentClearance)
        }
        .tracksRootTabScroll()
      }
    }
    .navigationTitle("人物")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "名前・メモを検索")
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false) {
        ToolbarIconButton("人物を検索", icon: .magnifyingglass) { isSearching = true }
      }
      ToolbarActionItem(usesSystemBackground: false) {
        ToolbarIconButton("人を追加・編集", icon: .personBadgePlus) { isManaging = true }
          .labelStyle(.iconOnly)
      }
    }
    .onChange(of: model.sidebarSearchRequest) { _, request in
      if request != nil && isSidebarRoot && !model.isToolsPresented { isSearching = true }
    }
    .sheet(isPresented: $isManaging) {
      PeopleManagerSheet()
    }
  }

  /// Met most recently first; people never met keep their added order after.
  private var sortedPeople: [Person] {
    model.people.enumerated()
      .sorted { lhs, rhs in
        let left = model.meetings(withPerson: lhs.element.id).first?.createdAt
        let right = model.meetings(withPerson: rhs.element.id).first?.createdAt
        switch (left, right) {
        case let (left?, right?): return left > right
        case (.some, nil): return true
        case (nil, .some): return false
        case (nil, nil): return lhs.offset < rhs.offset
        }
      }
      .map(\.element)
  }

  private func caption(for person: Person) -> String {
    let count = model.meetingCount(forPerson: person.id)
    guard let last = model.meetings(withPerson: person.id).first?.createdAt else {
      let note = person.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      return note.isEmpty ? "記録はまだありません" : note
    }
    let calendar = Calendar.current
    let day: String
    if calendar.isDateInToday(last) { day = "今日" }
    else if calendar.isDateInYesterday(last) { day = "昨日" }
    else {
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "ja_JP")
      formatter.calendar = Calendar(identifier: .gregorian)
      formatter.dateFormat = "M/d(E)"
      day = formatter.string(from: last)
    }
    return "記録\(count)件 · \(day)"
  }
}
