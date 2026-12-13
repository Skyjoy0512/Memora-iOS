import SwiftUI

/// The first-run calendar card, presented by a native sheet. The sheet owns the
/// dim, drag, snap and dismissal; the content is the sheet surface, so there is
/// no second background animation. The READY_FOR_DEV frame `84:53` is a 371 pt
/// card inset 11 pt; the native inset sheet draws 377 pt inset 8 pt and scales
/// its content, so `sheetScale` restores the rendered Figma geometry. That
/// outer difference is documented in `UI_PRESENTATION_AUDIT.md`.
struct CalendarConnectionSheet: View {
  var onDismiss: () -> Void
  var onOpenSettings: () -> Void
  var onIOSCalendar: () async -> Bool

  @Environment(\.dynamicTypeSize) private var typeSize
  @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 24
  @ScaledMetric(relativeTo: .footnote) private var descriptionSize: CGFloat = 14
  @ScaledMetric(relativeTo: .subheadline) private var providerSize: CGFloat = 15
  @ScaledMetric(relativeTo: .footnote) private var laterSize: CGFloat = 14
  @State private var isRequesting = false
  @State private var alert: AlertState?

  /// The native inset sheet (iOS 26+) lays out its content at the screen width
  /// and scales it to the inset card (377 / 393 on a 393 pt screen). Design
  /// values are multiplied by the inverse so the rendered card keeps Figma's
  /// 371 × 523 proportions. A full-height sheet at an accessibility size has no
  /// inset, so it uses the design values directly.
  private var sheetScale: CGFloat {
    typeSize.isAccessibilitySize ? 1 : 393.0 / 377.0
  }

  private func scaled(_ value: CGFloat) -> CGFloat { value * sheetScale }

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
    }
    .ignoresSafeArea(.container, edges: typeSize.isAccessibilitySize ? [] : .bottom)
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

  /// 371 × 204 ambient hero. The Figma node uses a raster ambient gradient, so
  /// the exported image is used as-is rather than approximating it with a mesh.
  private var hero: some View {
    ZStack {
      Image("CalendarAmbientGradient")
        .resizable()
        .frame(maxWidth: .infinity)
        .frame(height: scaled(204))
        .accessibilityHidden(true)

      Rectangle()
        .fill(.white.opacity(0.85))
        .frame(width: scaled(186), height: scaled(1))
        .accessibilityHidden(true)

      HStack(spacing: scaled(24)) {
        calendarBadge(size: scaled(62), icon: "CalendarApple", iconSize: scaled(34))
        memoraBadge
        calendarBadge(size: scaled(62), icon: "CalendarGoogle",
                      iconSize: scaled(32), iconHeight: scaled(34))
      }
    }
    .frame(height: scaled(204))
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
      .frame(width: scaled(76), height: scaled(76))
      .overlay {
        MemoraSymbol(width: scaled(48), style: .black)
      }
  }

  private var content: some View {
    VStack(alignment: .leading, spacing: scaled(18)) {
      VStack(alignment: .leading, spacing: scaled(6)) {
        Text("予定を、記録へ。")
          .font(.system(size: titleSize * sheetScale, weight: .semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(minHeight: scaled(35), alignment: .leading)

        Text("カレンダーを連携して、会議の予定と議事録をひとつの場所で管理。")
          .font(.system(size: descriptionSize * sheetScale))
          .foregroundStyle(.secondary)
          .lineSpacing(scaled(4))
          .fixedSize(horizontal: false, vertical: true)
          .frame(minHeight: scaled(42), alignment: .leading)
      }

      VStack(spacing: scaled(8)) {
        providerRow(
          title: "Appleカレンダー",
          icon: "CalendarApple",
          iconSize: scaled(25),
          isBusy: isRequesting
        ) {
          connectIOSCalendar()
        }

        providerRow(
          title: "Googleカレンダー",
          icon: "CalendarGoogle",
          iconSize: scaled(23),
          iconHeight: scaled(24.5),
          isBusy: false
        ) {
          alert = .googleUnavailable
        }
      }

      Button("あとで設定する", action: onDismiss)
        .font(.system(size: laterSize * sheetScale))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .frame(minHeight: scaled(40))
    }
    .frame(maxWidth: scaled(323))
    .frame(maxWidth: .infinity)
    .padding(.top, scaled(22))
    .padding(.bottom, scaled(18))
  }

  private func providerRow(title: String, icon: String, iconSize: CGFloat,
                          iconHeight: CGFloat? = nil, isBusy: Bool,
                          action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: scaled(12)) {
        Image(icon)
          .resizable()
          .scaledToFit()
          .frame(width: iconSize, height: iconHeight ?? iconSize)
          .frame(width: scaled(30), height: scaled(30))

        Text(title)
          .font(.system(size: providerSize * sheetScale, weight: .medium))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
          .minimumScaleFactor(0.8)

        Spacer(minLength: 0)

        if isBusy {
          ProgressView()
            .controlSize(.small)
            .tint(MemoraPalette.textPrimary)
        } else {
          Image(icon: .chevronRight, size: scaled(18))
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      }
      .padding(.horizontal, scaled(15))
      .frame(height: scaled(56))
      .frame(maxWidth: .infinity)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: scaled(16)))
      .overlay {
        RoundedRectangle(cornerRadius: scaled(16))
          .strokeBorder(MemoraPalette.border, lineWidth: scaled(1))
      }
      .contentShape(RoundedRectangle(cornerRadius: scaled(16)))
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
