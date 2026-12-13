import SwiftUI
import UIKit

/// The first-run calendar card. It is a custom bottom card rather than a native
/// sheet so the 371 pt card, the photo header and the exact button rhythm can
/// match the approved design; the overlay still owns the whole screen, so the
/// content behind cannot be tapped.
struct CalendarConnectionSheet: View {
  var onDismiss: () -> Void
  var onOpenSettings: () -> Void
  var onIOSCalendar: () async -> Bool

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isRequesting = false
  @State private var message: String?

  var body: some View {
    ZStack(alignment: .bottom) {
      Rectangle()
        .fill(.ultraThinMaterial)
        .opacity(0.42)
        .overlay(Color.black.opacity(0.24))
        .ignoresSafeArea()
        .onTapGesture(perform: onDismiss)
        .accessibilityHidden(true)

      card
        .padding(.bottom, 6)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    .animation(reduceMotion ? nil : .spring(duration: 0.35), value: isRequesting)
    .accessibilityElement(children: .contain)
    .accessibilityAddTraits(.isModal)
    .accessibilityAction(.escape, onDismiss)
  }

  private var card: some View {
    VStack(spacing: 0) {
      Image("CalendarConnectionPhoto")
        .resizable()
        .scaledToFill()
        .frame(width: 371, height: 239)
        .clipped()
        .accessibilityHidden(true)

      VStack(spacing: 0) {
        Text("カレンダーを連携")
          .font(.system(size: 20, weight: .bold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .padding(.top, 26)

        Text("会議の予定を同期して、録音から議事録までをスムーズに。\n予定と記録をひとつの場所で管理できます。")
          .font(.system(size: 12, weight: .regular))
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
          .lineSpacing(2)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.top, 11)
          .padding(.horizontal, 16)

        VStack(spacing: 5) {
          calendarButton(
            title: "iOSカレンダー",
            icon: AnyView(
              Image(icon: .infoCircleFill, size: 16)
                .foregroundStyle(.white)
            ),
            isBusy: isRequesting
          ) {
            guard !isRequesting else { return }
            isRequesting = true
            message = nil
            Task {
              let granted = await onIOSCalendar()
              isRequesting = false
              if !granted {
                message = "カレンダーへのアクセスが許可されていません。設定から許可してください。"
              }
            }
          }

          calendarButton(
            title: "Googleカレンダー",
            icon: AnyView(
              Image("CalendarGoogle")
                .resizable()
                .scaledToFit()
                .frame(width: 19, height: 19)
            ),
            isBusy: false
          ) {
            message = "Googleカレンダーはまだ接続されていません。iOSカレンダーをご利用ください。"
          }
        }
        .padding(.top, 2)

        if let message {
          VStack(spacing: 4) {
            Text(message)
              .font(.system(size: 12))
              .foregroundStyle(MemoraPalette.textSecondary)
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
            Button("設定を開く", action: onOpenSettings)
              .font(.system(size: 13, weight: .medium))
              .foregroundStyle(MemoraPalette.textPrimary)
          }
          .padding(.top, 8)
          .padding(.horizontal, 16)
        }

        Button("あとで設定する", action: onDismiss)
          .font(.system(size: 14))
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minHeight: 44)
          .padding(.top, 4)

        Spacer(minLength: 0)
      }
      .frame(maxWidth: .infinity)
      .background(MemoraPalette.card)
    }
    .frame(width: 371, height: 505)
    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    .accessibilityElement(children: .contain)
    .accessibilityLabel("カレンダーを連携")
  }

  private func calendarButton(title: String, icon: AnyView, isBusy: Bool,
                              action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 8) {
        icon
        if isBusy {
          ProgressView()
            .controlSize(.small)
            .tint(.white)
        } else {
          Text(title)
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(.white)
        }
      }
      .frame(width: 331, height: 47)
      .background(Color.black, in: Capsule())
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .accessibilityHint(title == "iOSカレンダー" ? "カレンダーへのアクセスを確認します" : "Googleカレンダーはまだ接続できません")
  }
}
