import SwiftUI

/// Searches records and tasks. The first row hands the same words to Ask AI.
struct RecordSearchSheet: View {
  var ask: (String) -> Void

  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var query = ""
  @State private var filters = SearchFilters()

  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        if CollectionSearch.hasQuery(query) { filterBar }
        resultsView
      }
      .navigationTitle("検索")
      .navigationBarTitleDisplayMode(.inline)
      .searchable(text: $query, prompt: "会議、発言、決定、タスク")
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          ToolbarIconButton("完了", icon: .checkmark) { dismiss() }
        }
      }
      .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    }
  }

  private var resultsView: some View {
    // Each search walks every record's text, so it runs once per redraw and
    // the list, the animation keys and the empty state share the result.
    let hasQuery = CollectionSearch.hasQuery(query)
    let matchingMeetings = hasQuery ? model.searchMeetings(matching: query, filters: filters) : []
    let matchingTasks = hasQuery ? model.searchTasks(matching: query, filters: filters) : []

    return List {
      if !hasQuery {
        Section {
          CollectionSearchState(title: "会話を検索",
            message: "タイトル、発言、決定、タスクから探せます。", isEmbedded: true)
        }
        .listRowSeparator(.hidden)
      } else {
        Section {
          Button {
            let question = query.trimmingCharacters(in: .whitespacesAndNewlines)
            dismiss()
            ask(question)
          } label: {
            HStack(spacing: MemoraSpacing.md) {
              MemoraSymbol(width: MemoraBrandTokens.inlineSymbolWidth, variant: .compact)
                .accessibilityHidden(true)
              Text("検索語をMemoraに聞く")
                .font(MemoraTypography.body.weight(.semibold))
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: 0)
              MemoraDisclosureArrow()
            }
            .padding(.horizontal, MemoraSpacing.md)
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowMinHeight, alignment: .leading)
            .background(MemoraPalette.card,
                        in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
            .overlay {
              RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous)
                .strokeBorder(MemoraPalette.border, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
          }
          .accessibilityLabel("検索語をMemoraに聞く")
          .accessibilityHint("入力した検索語を質問として送信します")
        }

        if matchingMeetings.isEmpty && matchingTasks.isEmpty {
          Section {
            if filters.isActive {
              CollectionSearchState(title: "条件に合う結果がありません",
                message: "絞り込みを解除するか、別の語句を入力してください。",
                clear: { filters.reset() }, clearTitle: "絞り込みを解除", isEmbedded: true)
            } else {
              CollectionSearchState(title: "見つかりませんでした",
                message: "別の語句を入力してください。", isEmbedded: true)
            }
          }
          .listRowSeparator(.hidden)
        }

        if !matchingMeetings.isEmpty {
          Section("会話") {
            ForEach(matchingMeetings) { meeting in
              NavigationLink {
                MeetingDetailView(meetingID: meeting.id)
              } label: {
                MeetingRow(meeting: meeting, showsDisclosure: false, highlightQuery: query)
              }
              .navigationLinkIndicatorVisibility(.hidden)
            }
          }
        }

        if !matchingTasks.isEmpty {
          Section("タスク") {
            ForEach(matchingTasks) { task in
              TaskRow(task: task, showsSource: true, highlightQuery: query)
            }
          }
        }
      }
    }
    .memoraPlainList()
  }

  /// Narrows the results by period, person, project and state. Kept above the
  /// results so a filter is never scrolled out of sight while it is applied.
  private var filterBar: some View {
    Group {
      if typeSize.isAccessibilitySize {
        Menu {
          periodMenu
          personMenu
          spaceMenu
          statusMenu
          if filters.isActive { Button("絞り込みを解除") { filters.reset() } }
        } label: {
          filterChip(title: filters.isActive ? "絞り込み中" : "絞り込み",
            symbol: .line3HorizontalDecrease, isActive: filters.isActive)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.lg)
      } else {
        ScrollView(.horizontal) {
          HStack(spacing: MemoraSpacing.sm) {
            periodMenu
            personMenu
            spaceMenu
            statusMenu
            if filters.isActive {
              Button { filters.reset() } label: {
                filterChip(title: "解除", symbol: .xmarkCircle, isActive: false, showsMenuIndicator: false)
              }
              .accessibilityLabel("絞り込みを解除")
            }
          }
          .padding(.horizontal, MemoraSpacing.lg)
        }
        .scrollIndicators(.hidden)
      }
    }
    .padding(.vertical, MemoraSpacing.sm)
    .background(MemoraPalette.background)
  }

  private var periodMenu: some View {
    Menu {
      Picker("期間", selection: $filters.period) {
        ForEach(SearchFilters.Period.allCases) { period in
          Text(period.title).tag(period)
        }
      }
    } label: {
      filterChip(
        title: filters.period == .all ? "期間" : filters.period.title,
        symbol: .calendar,
        isActive: filters.period != .all
      )
    }
    .accessibilityLabel("期間で絞り込む")
    .accessibilityValue(filters.period.title)
  }

  private var personMenu: some View {
    Menu {
      Picker("人", selection: $filters.personID) {
        Text("すべて").tag(UUID?.none)
        ForEach(model.people) { person in
          Text(person.name).tag(UUID?.some(person.id))
        }
      }
    } label: {
      filterChip(
        title: filters.personID.flatMap { model.person(id: $0)?.name } ?? "人",
        symbol: .person,
        isActive: filters.personID != nil
      )
    }
    .accessibilityLabel("人で絞り込む")
    .accessibilityValue(filters.personID.flatMap { model.person(id: $0)?.name } ?? "すべて")
  }

  private var spaceMenu: some View {
    Menu {
      Picker("フォルダ", selection: $filters.spaceID) {
        Text("すべて").tag(UUID?.none)
        ForEach(model.spaces) { space in
          Text(space.name).tag(UUID?.some(space.id))
        }
      }
    } label: {
      filterChip(
        title: filters.spaceID.flatMap { model.space(id: $0)?.name } ?? "フォルダ",
        symbol: .folder,
        isActive: filters.spaceID != nil
      )
    }
    .accessibilityLabel("フォルダで絞り込む")
    .accessibilityValue(filters.spaceID.flatMap { model.space(id: $0)?.name } ?? "すべて")
  }

  private var statusMenu: some View {
    Menu {
      Picker("状態", selection: $filters.status) {
        Text("すべて").tag(SearchFilters.Status?.none)
        ForEach(SearchFilters.Status.allCases) { status in
          Text(status.title).tag(SearchFilters.Status?.some(status))
        }
      }
    } label: {
      filterChip(
        title: filters.status?.title ?? "状態",
        symbol: .checkmarkCircle,
        isActive: filters.status != nil
      )
    }
    .accessibilityLabel("状態で絞り込む")
    .accessibilityValue(filters.status?.title ?? "すべて")
  }

  private func filterChip(title: String, symbol: MemoraIcon, isActive: Bool, showsMenuIndicator: Bool = true) -> some View {
    HStack(spacing: MemoraSpacing.xs) {
      Image(icon: symbol, size: MemoraIconMetrics.accessory)
      Text(title)
      if showsMenuIndicator { Image(icon: .chevronDown, size: MemoraIconMetrics.accessory) }
    }
    .font(MemoraTypography.secondary.weight(.medium))
    .foregroundStyle(MemoraPalette.textPrimary)
    .padding(.horizontal, MemoraSpacing.md)
    .padding(.vertical, MemoraSpacing.sm)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .background(isActive ? MemoraPalette.selection : MemoraPalette.secondaryBackground, in: Capsule())
    .contentShape(Capsule())
  }
}
