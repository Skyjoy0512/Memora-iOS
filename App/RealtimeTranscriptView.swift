import SwiftUI

/// The live transcription shown in the recording sheet. Settled lines read
/// normally; the line still being recognised is lighter. When nothing can run,
/// it says why instead of showing an empty box.
struct RealtimeTranscriptView: View {
  var service: RealtimeTranscriptionService
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var position = ConversationScrollState()
  @State private var isUserScrolling = false
  @State private var followsLatest = true

  var body: some View {
    if service.history.lines.isEmpty, service.volatileText.isEmpty {
      VStack(spacing: 10) {
        Image(icon: .textBubble, size: 22)
          .foregroundStyle(.primary)
        Text(service.unavailableReason ?? "録音を終えると文字起こしします")
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .padding(.horizontal, MemoraSpacing.xl)
    } else {
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 8) {
            if service.history.hasTrimmedHistory {
              Text("ライブ表示は直近200文、長い発言は末尾のみです。全文は保存した音声から文字起こしします。")
                .font(MemoraTypography.metadata).foregroundStyle(.secondary)
            }
            if let reason = service.unavailableReason {
              Text(reason).font(MemoraTypography.metadata).foregroundStyle(.secondary)
            }
            ForEach(service.history.lines) { line in
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                if let timestamp = line.timestamp {
                  Text(MinutesDateFormat.clock(timestamp))
                    .font(MemoraTypography.caption)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .monospacedDigit()
                }
                Text(line.text)
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .frame(maxWidth: .infinity, alignment: .leading)
              }
              .accessibilityElement(children: .combine)
              .memoraEnter()
            }
            if !service.volatileText.isEmpty {
              Text(service.volatileText)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if service.isRunning {
              MemoraSkeleton(rowCount: 1)
                .frame(maxWidth: 220)
                .memoraEnter()
            }
            Color.clear
              .frame(height: 1)
              .id("liveBottom")
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onChange(of: service.history.totalLines) { _, _ in
          guard followsLatest else { return }
          withAnimation(reduceMotion ? nil : .smooth(duration: 0.2)) {
            proxy.scrollTo("liveBottom", anchor: .bottom)
          }
        }
        .onScrollGeometryChange(for: ConversationScrollState.Viewport.self) { geometry in
          .init(offset: geometry.contentOffset.y, height: geometry.containerSize.height,
            contentHeight: geometry.contentSize.height)
        } action: { _, viewport in
          if isUserScrolling {
            followsLatest = viewport.distanceToLatest <= ConversationScrollState.jumpDistance
          }
          if position.update(viewport, isUserDriven: isUserScrolling) {
            proxy.scrollTo("liveBottom", anchor: .bottom)
          }
        }
        .onScrollPhaseChange { _, phase in
          isUserScrolling = phase == .tracking || phase == .interacting || phase == .decelerating
        }
        .overlay(alignment: .bottomTrailing) {
          if position.showsJump {
            Button {
              followsLatest = true
              withAnimation(reduceMotion ? nil : MemoraMotion.control) {
                proxy.scrollTo("liveBottom", anchor: .bottom)
              }
            } label: {
              Label("最新へ戻る", icon: .chevronDown)
                .padding(.horizontal, 12).frame(minHeight: 44)
                .background(.regularMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(8)
          }
        }
      }
    }
  }
}
