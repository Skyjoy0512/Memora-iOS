import EventKit
import SwiftUI

/// The calendar connection sheet. It moves in place from choosing where the
/// calendar lives, to choosing which calendars Home shows, to the honest
/// permission explanation when access was refused. It never invents a
/// connection and never closes the sheet just because permission was granted.
struct CalendarConnectionSheet: View {
  var onDismiss: () -> Void
  var onFinish: () -> Void = {}
  var onOpenSettings: () -> Void
  var onIOSCalendar: () async -> Bool
  var onContentHeight: (CGFloat) -> Void = { _ in }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage("memora.journal.calendarIDs") private var selectedIDsValue = ""

  @State private var stage: Stage = .choose
  @State private var isRequesting = false
  @State private var calendars: [ConnectionCalendar] = []
  @State private var selectedIDs: Set<String> = []
  @State private var initializedSelection = false

  private enum Stage: Equatable {
    case choose
    case connected
    case denied
  }

  private struct ConnectionCalendar: Identifiable, Hashable {
    var id: String
    var title: String
    var source: String

    var startsOff: Bool {
      title.contains("家族") || title.contains("誕生") || source.contains("連絡先")
    }
  }

  var body: some View {
    ScrollView {
      Group {
        switch stage {
        case .choose:
          chooseContent
        case .connected:
          connectedContent
        case .denied:
          deniedContent
        }
      }
      .frame(maxWidth: .infinity)
      .padding(.bottom, MemoraSpacing.xl)
      .onGeometryChange(for: CGFloat.self) { proxy in
        proxy.size.height
      } action: { height in
        onContentHeight(max(320, height))
      }
      .animation(reduceMotion ? nil : MemoraMotion.control, value: stage)
    }
    .scrollBounceBehavior(.basedOnSize)
    .background(MemoraPalette.background)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .memoraScreenEntrance()
    .task(id: stage) {
      guard stage == .connected else { return }
      await loadCalendars()
    }
  }

  // MARK: - Choose

  private var chooseContent: some View {
    VStack(spacing: MemoraSpacing.lg) {
      MemoraLivingIllustration(illustration: .link)
        .frame(maxWidth: .infinity)
        .memoraEnter()

      VStack(spacing: MemoraSpacing.sm) {
        Text("予定とノートを、ひとつに")
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.center)
          .memoraTitleReveal()
          .accessibilityAddTraits(.isHeader)
        Text("つなぐカレンダーを選んでください。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
      }
      .memoraEnter()

      VStack(spacing: MemoraSpacing.md) {
        Button(action: connectIOSCalendar) {
          HStack(spacing: MemoraSpacing.md) {
            Image("CalendarApple")
              .resizable()
              .scaledToFit()
              .frame(width: 28, height: 28)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text("iPhoneのカレンダー")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("Googleの予定も、入れてあれば出ます")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isRequesting {
              MemoraSpinner(size: 16, label: "確認中")
            } else {
              MemoraDisclosureArrow()
            }
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.vertical, MemoraSpacing.sm)
          .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .buttonStyle(MemoraRowButtonStyle())
        .disabled(isRequesting)
        .accessibilityLabel("iPhoneのカレンダー")
        .accessibilityHint("カレンダーへのアクセスを確認します")
        .memoraEnter()

        Button {} label: {
          HStack(spacing: MemoraSpacing.md) {
            Image("CalendarGoogle")
              .resizable()
              .scaledToFit()
              .frame(width: 28, height: 28)
              .opacity(0.5)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text("Googleカレンダー")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
              Text("Googleに直接つなぐ")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("準備中")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .padding(.horizontal, MemoraSpacing.sm)
              .padding(.vertical, MemoraSpacing.xs)
              .background(MemoraPalette.selection, in: Capsule())
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.vertical, MemoraSpacing.sm)
          .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(true)
        .accessibilityLabel("Googleカレンダー")
        .accessibilityValue("準備中")
        .accessibilityHint("Googleカレンダーはまだ接続できません")
        .memoraEnter()
      }
      .padding(.horizontal, MemoraSpacing.xxl)

      Button("あとで") {
        InteractionFeedback.shared.send(.tap)
        onDismiss()
      }
      .font(MemoraTypography.secondary)
      .foregroundStyle(MemoraPalette.textSecondary)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .buttonStyle(MemoraQuietButtonStyle())
      .memoraEnter()
    }
    .padding(.top, MemoraSpacing.xxl)
  }

  // MARK: - Connected

  private var connectedContent: some View {
    VStack(spacing: MemoraSpacing.md) {
      MemoraDoneFlower(width: 120)
        .frame(maxWidth: .infinity)
        .memoraEnter()

      VStack(spacing: MemoraSpacing.sm) {
        Text("つながりました")
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .memoraTitleReveal()
          .accessibilityAddTraits(.isHeader)
        Text("ホームに出すカレンダーを選べます")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
      }
      .memoraEnter()

      calendarChoiceCard
        .memoraEnter()

      Text("あとから 設定 › 連携サービス で変えられます")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.xxl)
        .memoraEnter()

      Button {
        finishConnected()
      } label: {
        Text("ホームに出す")
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle(height: MemoraSpacing.rowMinHeight))
      .disabled(selectedIDs.isEmpty)
      .accessibilityHint(selectedIDs.isEmpty ? "1つ以上選んでください" : "")
      .padding(.horizontal, MemoraSpacing.screen)
      .memoraEnter()

      if selectedIDs.isEmpty {
        Text("1つ以上選んでください")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
          .memoraEnter()
      }
    }
    .padding(.top, MemoraSpacing.xl)
  }

  private var calendarChoiceCard: some View {
    VStack(spacing: 0) {
      if calendars.isEmpty {
        MemoraEmptyNote("選べるカレンダーがありません。")
          .padding(.vertical, MemoraSpacing.lg)
          .padding(.horizontal, MemoraSpacing.lg)
      } else {
        ForEach(Array(calendars.enumerated()), id: \.element.id) { index, calendar in
          if index > 0 {
            MemoraRowDivider(leadingInset: MemoraSpacing.lg,
                             trailingInset: MemoraSpacing.lg)
          }
          Toggle(isOn: selectionBinding(for: calendar)) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text(calendar.title)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
              Text(calendar.source)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .lineLimit(1)
            }
          }
          .tint(MemoraPalette.switchOn)
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: 68)
        }
      }
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .padding(.horizontal, MemoraSpacing.screen)
  }

  // MARK: - Denied

  private var deniedContent: some View {
    VStack(spacing: MemoraSpacing.lg) {
      MemoraLivingIllustration(illustration: .lock, width: 180)
        .frame(maxWidth: .infinity)
        .memoraEnter()

      VStack(spacing: MemoraSpacing.sm) {
        Text("カレンダーを見られません")
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.center)
          .memoraTitleReveal()
          .accessibilityAddTraits(.isHeader)
        Text("iPhoneの設定で、Memoraにカレンダーを許可してください。録音は、つながなくても使えます。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
          .lineSpacing(MemoraSpacing.xs)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, MemoraSpacing.screen)
      }
      .memoraEnter()

      VStack(spacing: 0) {
        permissionStep(number: "1", text: "「設定を開く」を押す")
        MemoraRowDivider()
          .padding(.horizontal, MemoraSpacing.lg)
        permissionStep(number: "2", text: "カレンダーを許可する")
      }
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .padding(.horizontal, MemoraSpacing.xxl)
      .memoraEnter()

      Button {
        InteractionFeedback.shared.send(.tap)
        onOpenSettings()
      } label: {
        Text("設定を開く")
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle(height: MemoraSpacing.rowMinHeight))
      .padding(.horizontal, MemoraSpacing.screen)
      .memoraEnter()

      Button("あとで") {
        InteractionFeedback.shared.send(.tap)
        onDismiss()
      }
      .font(MemoraTypography.secondary)
      .foregroundStyle(MemoraPalette.textSecondary)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .buttonStyle(MemoraQuietButtonStyle())
      .memoraEnter()
    }
    .padding(.top, MemoraSpacing.xl)
  }

  private func permissionStep(number: String, text: String) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Text(number)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minWidth: MemoraSpacing.xl, alignment: .leading)
      Text(text)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: MemoraSpacing.rowMinHeight)
    .accessibilityElement(children: .combine)
  }

  // MARK: - Actions

  private func connectIOSCalendar() {
    guard !isRequesting else { return }
    InteractionFeedback.shared.send(.tap)
    isRequesting = true
    Task { @MainActor in
      let granted = await onIOSCalendar()
      isRequesting = false
      if granted {
        InteractionFeedback.shared.send(.success)
        withAnimation(reduceMotion ? nil : MemoraMotion.control) {
          stage = .connected
        }
      } else {
        withAnimation(reduceMotion ? nil : MemoraMotion.control) {
          stage = .denied
        }
      }
    }
  }

  private func selectionBinding(for calendar: ConnectionCalendar) -> Binding<Bool> {
    Binding(
      get: { selectedIDs.contains(calendar.id) },
      set: { isOn in
        InteractionFeedback.shared.send(.selection)
        if isOn { selectedIDs.insert(calendar.id) } else { selectedIDs.remove(calendar.id) }
      }
    )
  }

  private func finishConnected() {
    guard !selectedIDs.isEmpty else { return }
    InteractionFeedback.shared.send(.tap)
    selectedIDsValue = selectedIDs.sorted().joined(separator: "\n")
    onFinish()
    onDismiss()
  }

  @MainActor
  private func loadCalendars() async {
    let rows = await Task.detached(priority: .userInitiated) { () -> [ConnectionCalendar] in
      EKEventStore().calendars(for: .event).map { calendar in
        ConnectionCalendar(
          id: calendar.calendarIdentifier,
          title: calendar.title,
          source: calendar.source.title
        )
      }
    }.value
    guard !Task.isCancelled else { return }
    calendars = rows
    if !initializedSelection {
      let stored = selectedIDsValue.split(separator: "\n").map(String.init)
      if stored.isEmpty {
        selectedIDs = Set(rows.filter { !$0.startsOff }.map(\.id))
      } else {
        let known = Set(rows.map(\.id))
        let valid = stored.filter { known.contains($0) }
        selectedIDs = Set(valid.isEmpty ? rows.map(\.id) : valid)
      }
      initializedSelection = true
    }
  }
}
