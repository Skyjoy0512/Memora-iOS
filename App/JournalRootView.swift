import SwiftUI

/// The Journal tab. It opens on today's line, or on the first-run page when
/// there is nothing and the journal has not been started yet.
struct JournalRootView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage(JournalPreferences.startedKey) private var journalStarted = false

  var onOpenSidebar: () -> Void

  @State private var isSearchPresented = false
  @Namespace private var dayNamespace

  private var hasJournalContent: Bool {
    !model.meetings.isEmpty || !model.lifeLogEntries.isEmpty || !model.ownTasks.isEmpty
  }

  private var showsEmptyState: Bool {
    !journalStarted && !hasJournalContent
  }

  var body: some View {
    @Bindable var model = model
    NavigationStack(path: $model.journalPath) {
      ScrollViewReader { proxy in
      Group {
        if showsEmptyState {
          emptyState
        } else {
          journalPages
        }
      }
      .onChange(of: model.tabReselectRequest) { _, request in
        guard request?.tab == .journal else { return }
        isSearchPresented = false
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
          proxy.scrollTo("journal.top", anchor: .top)
        }
      }
      .background(MemoraPalette.background)
      .navigationTitle("ジャーナル")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
          ToolbarIconButton("メニュー", icon: .line3Horizontal) { onOpenSidebar() }
        }
        if !showsEmptyState {
          ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing) {
            ToolbarIconButton("ジャーナルを検索", icon: .magnifyingglass) {
              InteractionFeedback.shared.send(.tap)
              isSearchPresented = true
            }
          }
        }
        ToolbarMenuActionItem {
          Menu {
            journalOptionsMenu
          } label: {
            ToolbarMenuGlyph("その他", icon: .ellipsis)
          }
        }
      }
      .navigationDestination(for: LibraryRoute.self) { LibraryDestinationView(route: $0) }
      .sheet(isPresented: $isSearchPresented) {
        RecordSearchSheet { question in
          model.selectedTab = .askAI
          Task {
            try? await Task.sleep(for: .milliseconds(250))
            _ = model.sendAIChat(question)
          }
        }
      }
      }
    }
    .accessibilityIdentifier("journal.root")
  }

  private var journalPages: some View {
    @Bindable var model = model
    return ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        JournalModePicker(mode: $model.journalMode)
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.top, MemoraSpacing.xs)
          .memoraEnter()
          .id("journal.top")

        Group {
          switch model.journalMode {
          case .day:
            JournalDayView(selectedDate: $model.journalSelectedDate, selectionNamespace: dayNamespace)
          case .week:
            JournalWeekView(selectedDate: model.journalSelectedDate, onOpenDay: { day in
              openDay(day, feedback: .selection)
            }, onChangeWeek: { day in
              withAnimation(reduceMotion ? nil : MemoraMotion.control) { model.journalSelectedDate = day }
            })
          case .month:
            JournalMonthView(selectedDate: model.journalSelectedDate, selectionNamespace: dayNamespace) { day in
              openDay(day, feedback: .tap)
            }
          }
        }
        .memoraSwitchFade(on: model.journalMode)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.bottom, model.bottomContentClearance)
    }
    .scrollDismissesKeyboard(.immediately)
    .tracksRootTabScroll()
    .memoraTabContent(isSelected: model.selectedTab == .journal)
    .memoraScreenEntrance()
  }

  private func openDay(_ day: Date, feedback: InteractionFeedback.Kind) {
    InteractionFeedback.shared.send(feedback)
    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.44)) {
      model.journalSelectedDate = Calendar.current.startOfDay(for: day)
      model.journalMode = .day
    }
  }

  @ViewBuilder
  private var journalOptionsMenu: some View {
    Button("ふりかえりを開く", icon: .chartBar) {
      InteractionFeedback.shared.send(.tap)
      model.journalPath.append(.journalRecap(model.journalSelectedDate))
    }
    Button("ジャーナルに残すもの", icon: .gearshape) {
      InteractionFeedback.shared.send(.tap)
      model.journalPath.append(.journalSettings)
    }
    Button("これまでの記録", icon: .calendar) {
      InteractionFeedback.shared.send(.tap)
      model.journalPath.append(.journalArchive)
    }
  }

  private var emptyState: some View {
    ScrollView {
      VStack(spacing: MemoraSpacing.xxl + MemoraSpacing.xs) {
        MemoraDayLine(segments: [
          .init(kind: .quiet, length: 58),
          .init(kind: .talk, length: 54, loop: 16),
          .init(kind: .quiet, length: 38),
          .init(kind: .talk, length: 66, loop: 17),
          .init(kind: .quiet, length: 74),
        ], axis: .horizontal, lineWidth: 3.2, isWritten: false)
        .frame(height: 56)
        .memoraEnter()
        .id("journal.top")

        VStack(spacing: MemoraSpacing.sm) {
          Text("1日が、1本の線になります")
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
          Text("話した所だけ、線がほどけます。\n夜に、その日のことをまとめます。")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.center)
            .lineSpacing(MemoraSpacing.xxs)
            .fixedSize(horizontal: false, vertical: true)
        }
        .memoraEnter()

        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          emptyFeatureRow(icon: .waveform, title: "ノートと録音", detail: "今あるものを、時間の順に並べます")
          emptyFeatureRow(icon: .calendar, title: "予定", detail: "カレンダーをつなぐと入ります")
          emptyFeatureRow(icon: .mappin, title: "写真と場所", detail: "仕事の日も、休みの日も残ります")
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.vertical, MemoraSpacing.xl + MemoraSpacing.xxs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .padding(.horizontal, MemoraSpacing.xxl + MemoraSpacing.xs)
        .memoraEnter()

        Button {
          InteractionFeedback.shared.send(.tap)
          journalStarted = true
          model.journalPath.append(.journalSettings)
        } label: {
          Text("ジャーナルを始める")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 52))
        .padding(.horizontal, MemoraSpacing.xxl + MemoraSpacing.xs)
        .memoraEnter()
      }
      .padding(.top, MemoraSpacing.page + MemoraSpacing.section + MemoraSpacing.xxs)
      .padding(.bottom, model.bottomContentClearance)
      .frame(maxWidth: .infinity)
    }
    .scrollDismissesKeyboard(.immediately)
    .tracksRootTabScroll()
    .memoraTabContent(isSelected: model.selectedTab == .journal)
    .memoraScreenEntrance()
  }

  private func emptyFeatureRow(icon: MemoraIcon, title: String, detail: String) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Image(icon: icon, size: 24)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text(detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
    }
    .accessibilityElement(children: .combine)
  }
}
