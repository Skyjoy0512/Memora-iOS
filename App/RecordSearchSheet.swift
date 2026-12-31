import SwiftUI

/// Searches records and tasks. The first row hands the same words to Ask AI.
struct RecordSearchSheet: View {
  var ask: (String) -> Void

  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var query = ""
  @State private var filters = SearchFilters()
  @State private var selectedNotes: Set<UUID>?
  @State private var openRow: UUID?
  @State private var openedNote: OpenedNote?
  @FocusState private var isQueryFocused: Bool

  private struct OpenedNote: Hashable, Identifiable { var id: UUID }

  var body: some View {
    NavigationStack {
      ZStack {
        MemoraPalette.background.ignoresSafeArea()
        VStack(spacing: 0) {
          searchHeader
          if CollectionSearch.hasQuery(query) { filterBar }
          resultsView
        }
      }
      .toolbar(.hidden, for: .navigationBar)
      .noteSelection($selectedNotes) { dismiss() }
      .navigationDestination(item: $openedNote) { MeetingDetailView(meetingID: $0.id, leaveSheet: { dismiss() }) }
      .memoraScreenEntrance()
      .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
      .onChange(of: filters) { _, _ in
        InteractionFeedback.shared.send(.selection)
      }
    }
  }

  private var searchHeader: some View {
    HStack(spacing: MemoraSpacing.sm) {
      HStack(spacing: MemoraSpacing.sm) {
        Image(icon: .magnifyingglass, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
        TextField("会議、発言、決定、タスク", text: $query)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .focused($isQueryFocused)
          .submitLabel(.search)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .accessibilityLabel("会議、発言、決定、タスク")
          .accessibilityIdentifier("collection.search.input")
        if !query.isEmpty {
          Button {
            InteractionFeedback.shared.send(.selection)
            query = ""
          } label: {
            Image(icon: .xmarkCircle, size: MemoraIconMetrics.glyph)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("検索語を消去")
        }
      }
      .padding(.leading, MemoraSpacing.md)
      .padding(.trailing, query.isEmpty ? MemoraSpacing.md : MemoraSpacing.xxs)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .memoraGlass(in: Capsule(), interactive: true, backed: false)

      Button {
        InteractionFeedback.shared.send(.tap)
        dismiss()
      } label: {
        Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Circle())
          .memoraGlass(in: Circle(), interactive: true, backed: false)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("完了")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.top, MemoraSpacing.sm)
    .padding(.bottom, MemoraSpacing.xs)
  }

  private var resultsView: some View {
    // Each search walks every record's text, so it runs once per redraw and
    // the list, the animation keys and the empty state share the result.
    let hasQuery = CollectionSearch.hasQuery(query)
    let matchingMeetings = hasQuery ? model.searchMeetings(matching: query, filters: filters) : []
    let matchingTasks = hasQuery ? model.searchTasks(matching: query, filters: filters) : []

    return ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        if !hasQuery {
          CollectionSearchState(title: "会話を検索",
            message: "タイトル、発言、決定、タスクから探せます。", isEmbedded: true)
            .padding(.horizontal, MemoraSpacing.lg)
            .memoraEnter()
        } else {
          askMemoraRow
            .padding(.horizontal, MemoraSpacing.screen)
            .padding(.top, MemoraSpacing.md)
            .memoraEnter()

          if matchingMeetings.isEmpty && matchingTasks.isEmpty {
            if filters.isActive {
              CollectionSearchState(title: "条件に合う結果がありません",
                message: "絞り込みを解除するか、別の語句を入力してください。",
                clear: { filters.reset() }, clearTitle: "絞り込みを解除", isEmbedded: true)
            } else {
              CollectionSearchState(title: "見つかりませんでした",
                message: "別の語句を入力してください。", isEmbedded: true)
            }
          }

          if !matchingMeetings.isEmpty {
            resultHeading("会話", count: matchingMeetings.count)
            ForEach(Array(matchingMeetings.enumerated()), id: \.element.id) { index, meeting in
              NoteSwipeRow(meeting: meeting, selected: $selectedNotes, openRow: $openRow, highlightQuery: query) {
                isQueryFocused = false
                openedNote = OpenedNote(id: meeting.id)
              }
              .memoraEnter()
              if index < matchingMeetings.count - 1 {
                MemoraRowDivider()
              }
            }
            .padding(.horizontal, MemoraSpacing.screen)
          }

          if !matchingTasks.isEmpty {
            resultHeading("タスク", count: matchingTasks.count)
            ForEach(matchingTasks) { task in
              TaskRow(task: task, showsSource: true, highlightQuery: query)
                .padding(.horizontal, MemoraSpacing.screen)
                .padding(.vertical, MemoraSpacing.sm)
                .memoraEnter()
            }
          }
        }
      }
      .padding(.bottom, model.bottomContentClearance)
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .frame(maxWidth: .infinity)
    }
    .scrollDismissesKeyboard(.interactively)
    .tracksRootTabScroll()
  }

  private var askMemoraRow: some View {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return Button {
      InteractionFeedback.shared.send(.tap)
      dismiss()
      ask(trimmed)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Text("「\(trimmed)」をMemoraに聞く")
          .memoraCalmTitle(19)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
        Spacer(minLength: 0)
        MemoraSymbol(width: MemoraBrandTokens.inlineSymbolWidth, variant: .compact)
          .accessibilityHidden(true)
      }
      .padding(MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
      .memoraTone(.suna)
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel("検索語をMemoraに聞く")
    .accessibilityHint("入力した検索語を質問として送信します")
  }

  private func resultHeading(_ title: String, count: Int) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
      Text(title)
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      Text("\(count)件")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .memoraCount(count)
      Spacer(minLength: 0)
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.top, MemoraSpacing.xl)
    .padding(.bottom, MemoraSpacing.sm)
    .memoraEnter()
  }

  private func meetingResultRow(_ meeting: Meeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(meeting.displayTitle)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
      if !meeting.shortSummaryPreview.isEmpty {
        MemoraSearchHighlight.text(meeting.shortSummaryPreview, query: query)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      Text(meetingResultMeta(meeting))
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(2)
    }
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private func meetingResultMeta(_ meeting: Meeting) -> String {
    let date = Self.resultDayFormatter.string(from: meeting.createdAt)
    let participants = (meeting.participantIDs ?? []).compactMap { model.person(id: $0)?.name }
    if let first = participants.first {
      return "\(date) · \(first) \(MemoraFormat.meetingTime(meeting.createdAt))"
    }
    switch meeting.status {
    case .ready, .partialFailure:
      return "\(date) · 要約"
    default:
      break
    }
    return "\(date) · \(MemoraFormat.meetingTime(meeting.createdAt))"
  }


  private static let resultDayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M/d(E)"
    return formatter
  }()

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
            .memoraChipPop(isOn: filters.isActive)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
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
              .memoraChipPop(isOn: filters.isActive)
            }
          }
          .padding(.horizontal, MemoraSpacing.screen)
        }
        .scrollIndicators(.hidden)
      }
    }
    .padding(.vertical, MemoraSpacing.xs)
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
      .memoraChipPop(isOn: filters.period != .all)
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
      .memoraChipPop(isOn: filters.personID != nil)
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
      .memoraChipPop(isOn: filters.spaceID != nil)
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
      .memoraChipPop(isOn: filters.status != nil)
    }
    .accessibilityLabel("状態で絞り込む")
    .accessibilityValue(filters.status?.title ?? "すべて")
  }

  private func filterChip(title: String, symbol: MemoraIcon, isActive: Bool, showsMenuIndicator: Bool = true) -> some View {
    HStack(spacing: MemoraSpacing.xs) {
      Image(icon: symbol, size: 13)
      Text(title)
      if showsMenuIndicator { Image(icon: .chevronDown, size: 13) }
    }
    .font(MemoraTypography.secondary)
    .foregroundStyle(isActive ? MemoraPalette.actionLabel : MemoraPalette.textPrimary)
    .padding(.horizontal, MemoraSpacing.md)
    .padding(.vertical, MemoraSpacing.xs)
    .frame(minHeight: 34)
    .background(isActive ? MemoraPalette.action : MemoraPalette.card, in: Capsule())
    .frame(minHeight: MemoraSpacing.touchTarget)
    .contentShape(Capsule())
  }
}
