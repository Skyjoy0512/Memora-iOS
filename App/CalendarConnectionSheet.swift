import SwiftUI

/// The first-run calendar card, presented by a native sheet. The sheet owns the
/// dim, drag, snap and dismissal; the content is the sheet surface, so there is
/// no second background animation. The Figma frame is a 371 pt card at 393 pt;
/// the native inset sheet uses the available width, and the content is inset by
/// padding rather than a fixed 323 pt column.
struct CalendarConnectionSheet: View {
  var onDismiss: () -> Void
  var onOpenSettings: () -> Void
  var onIOSCalendar: () async -> Bool
  var onContentHeight: (CGFloat) -> Void = { _ in }

  @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 24
  @ScaledMetric(relativeTo: .footnote) private var descriptionSize: CGFloat = 14
  @ScaledMetric(relativeTo: .subheadline) private var providerSize: CGFloat = 15
  @ScaledMetric(relativeTo: .footnote) private var laterSize: CGFloat = 14
  @State private var isRequesting = false
  @State private var alert: AlertState?

  private enum AlertState: Int, Identifiable {
    case permissionDenied
    case googleUnavailable

    var id: Int { rawValue }

    var title: String {
      switch self {
      case .permissionDenied: "カレンダーにアクセスできません"
      case .googleUnavailable: "Googleカレンダーは未接続です"
      }
    }

    var message: String {
      switch self {
      case .permissionDenied:
        "カレンダーへのアクセスが許可されていません。設定から許可してください。"
      case .googleUnavailable:
        "Googleカレンダーはまだ接続されていません。現在はiOSカレンダーをご利用ください。"
      }
    }
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        hero
        content
      }
      .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
        onContentHeight(max(320, height))
      }
    }
    .scrollBounceBehavior(.basedOnSize)
    .background(MemoraPalette.card)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .alert(alert?.title ?? "", isPresented: isShowingAlert, presenting: alert) { state in
      if state == .permissionDenied {
        Button("設定を開く", action: onOpenSettings)
      }
      Button("閉じる", role: .cancel) {}
    } message: { state in
      Text(state.message)
    }
  }

  private var isShowingAlert: Binding<Bool> {
    Binding(get: { alert != nil }, set: { if !$0 { alert = nil } })
  }

  /// The hero follows the sheet width; the Figma's 371 × 204 ratio keeps the
  /// ambient image and the three badges in proportion on every screen.
  private var hero: some View {
    Color.clear
      .aspectRatio(371.0 / 204.0, contentMode: .fit)
      .overlay {
        ZStack {
          Image("CalendarAmbientGradient")
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .accessibilityHidden(true)

          Rectangle()
            .fill(.white.opacity(0.85))
            .frame(width: 186, height: 1)
            .accessibilityHidden(true)

          HStack(spacing: 24) {
            calendarBadge(size: 62, icon: "CalendarApple", iconSize: 34)
            memoraBadge
            calendarBadge(size: 62, icon: "CalendarGoogle",
                          iconSize: 32, iconHeight: 34)
          }
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Appleカレンダー、Memora、Googleカレンダー")
  }

  private func calendarBadge(size: CGFloat, icon: String,
                             iconSize: CGFloat, iconHeight: CGFloat? = nil) -> some View {
    Circle()
      .fill(.white)
      .frame(width: size, height: size)
      .overlay {
        Image(icon)
          .resizable()
          .scaledToFit()
          .frame(width: iconSize, height: iconHeight ?? iconSize)
      }
  }

  private var memoraBadge: some View {
    Circle()
      .fill(.white)
      .frame(width: 76, height: 76)
      .overlay {
        MemoraSymbol(width: MemoraBrandTokens.calendarBadgeSymbolWidth,
          style: .black, variant: .compact)
      }
  }

  private var content: some View {
    VStack(alignment: .leading, spacing: 18) {
      VStack(alignment: .leading, spacing: 6) {
        Text("予定を、記録へ。")
          .font(.system(size: titleSize, weight: .semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(minHeight: 35, alignment: .leading)

        Text("カレンダーを連携して、会議の予定と議事録をひとつの場所で管理。")
          .font(.system(size: descriptionSize))
          .foregroundStyle(.secondary)
          .lineSpacing(4)
          .fixedSize(horizontal: false, vertical: true)
          .frame(minHeight: 42, alignment: .leading)
      }

      VStack(spacing: 8) {
        providerRow(
          title: "Appleカレンダー",
          icon: "CalendarApple",
          iconSize: 25,
          isBusy: isRequesting
        ) {
          connectIOSCalendar()
        }

        providerRow(
          title: "Googleカレンダー",
          icon: "CalendarGoogle",
          iconSize: 23,
          iconHeight: 24.5,
          isBusy: false
        ) {
          alert = .googleUnavailable
        }
      }

      Button("あとで設定する", action: onDismiss)
        .font(.system(size: laterSize))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 40)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 24)
    .padding(.top, 22)
    .padding(.bottom, 18)
  }

  private func providerRow(title: String, icon: String, iconSize: CGFloat,
                          iconHeight: CGFloat? = nil, isBusy: Bool,
                          action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Image(icon)
          .resizable()
          .scaledToFit()
          .frame(width: iconSize, height: iconHeight ?? iconSize)
          .frame(width: 30, height: 30)

        Text(title)
          .font(.system(size: providerSize, weight: .medium))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)

        Spacer(minLength: 0)

        if isBusy {
          ProgressView()
            .controlSize(.small)
            .tint(MemoraPalette.textPrimary)
        } else {
          Image(icon: .chevronRight, size: 18)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      }
      .padding(.horizontal, 15)
      .frame(minHeight: 56)
      .frame(maxWidth: .infinity)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 16))
      .overlay {
        RoundedRectangle(cornerRadius: 16)
          .strokeBorder(MemoraPalette.border, lineWidth: 1)
      }
      .contentShape(RoundedRectangle(cornerRadius: 16))
    }
    .buttonStyle(.plain)
    .disabled(isBusy)
    .accessibilityLabel(title)
    .accessibilityHint(title == "Appleカレンダー"
      ? "カレンダーへのアクセスを確認します"
      : "Googleカレンダーはまだ接続できません")
  }

  private func connectIOSCalendar() {
    guard !isRequesting else { return }
    isRequesting = true
    Task {
      let granted = await onIOSCalendar()
      isRequesting = false
      if !granted {
        alert = .permissionDenied
      }
    }
  }
}
