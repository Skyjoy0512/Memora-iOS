import SwiftUI
import UIKit

/// The first-run calendar card, presented by a native sheet. The sheet owns the
/// dim, drag, snap and dismissal; the content is the sheet surface, so there is
/// no second background animation. The frame was 371 pt wide; the native sheet
/// is full width and the 11 pt side inset is a documented difference.
struct CalendarConnectionSheet: View {
  var onDismiss: () -> Void
  var onOpenSettings: () -> Void
  var onIOSCalendar: () async -> Bool

  @Environment(\.dynamicTypeSize) private var typeSize
  @ScaledMetric(relativeTo: .title3) private var titleSize: CGFloat = 20
  @ScaledMetric(relativeTo: .caption) private var descriptionSize: CGFloat = 12
  @ScaledMetric(relativeTo: .body) private var buttonTextSize: CGFloat = 16
  @ScaledMetric(relativeTo: .footnote) private var laterSize: CGFloat = 14
  @State private var isRequesting = false
  @State private var message: String?

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        Image("CalendarConnectionPhoto")
          .resizable()
          .scaledToFill()
          .frame(height: typeSize.isAccessibilitySize ? 180 : 239)
          .frame(maxWidth: .infinity)
          .clipped()
          .accessibilityHidden(true)

        content
      }
    }
    .scrollBounceBehavior(.basedOnSize)
    .background(MemoraPalette.card)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
  }

  private var content: some View {
    VStack(spacing: 0) {
        Text("カレンダーを連携")
          .font(.system(size: titleSize, weight: .bold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .padding(.top, 26)

        Text("会議の予定を同期して、録音から議事録までをスムーズに。\n予定と記録をひとつの場所で管理できます。")
          .font(.system(size: descriptionSize, weight: .regular))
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
          .font(.system(size: laterSize))
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minHeight: 44)
          .padding(.top, 4)

    }
    .frame(maxWidth: .infinity)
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
      .frame(maxWidth: 331)
      .padding(.vertical, 14)
      .background(Color.black, in: Capsule())
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .accessibilityHint(title == "iOSカレンダー" ? "カレンダーへのアクセスを確認します" : "Googleカレンダーはまだ接続できません")
  }
}
