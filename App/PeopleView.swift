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

    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.md) {
        if isSearching && !isAwaitingQuery && !people.isEmpty {
          Text("\(people.count)件の検索結果")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        LazyVGrid(columns: columns, spacing: MemoraSpacing.md) {
          ForEach(people) { person in
            NavigationLink(value: LibraryRoute.person(person.id)) { personCard(person) }
              .buttonStyle(MemoraRowButtonStyle())
              .memoraEnter()
          }
        }
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.sm)
      .padding(.bottom, MemoraSpacing.section)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(MemoraPalette.background)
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

  private var columns: [GridItem] {
    Array(repeating: GridItem(.flexible(minimum: 0), spacing: MemoraSpacing.md, alignment: .top),
          count: typeSize.isAccessibilitySize ? 1 : 2)
  }

  /// People stay on white cards: a colour here would read as their folder.
  private func personCard(_ person: Person) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(person.name)
        .memoraCalmTitle(20)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
      Spacer(minLength: MemoraSpacing.xs)
      HStack(alignment: .bottom, spacing: MemoraSpacing.xs) {
        PersonAvatar(name: person.name, size: 52, photoData: person.photoData)
        Spacer(minLength: 0)
        Text(caption(for: person).replacingOccurrences(of: " · ", with: "\n"))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
          .multilineTextAlignment(.trailing)
      }
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, minHeight: 148, alignment: .topLeading)
    .memoraCard()
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .combine)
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
    return "ノート\(count)件 · \(day)"
  }
}
