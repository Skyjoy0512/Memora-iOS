import SwiftUI

struct CaptureSessionDetails: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Binding var section: Section

  var body: some View {
    @Bindable var model = model
    return VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      if let message = model.recordingStatusMessage {
        Label(message, icon: .exclamationmarkTriangle)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      MemoraSectionPicker(items: Section.allCases, selection: $section, title: \.title,
                          compact: true, showsTrack: true)

      Group {
        switch section {
        case .notes:
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            TextField("タイトルを追加", text: $model.recordingTitle, axis: .vertical)
              .font(MemoraTypography.sectionHeading)
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineLimit(1...2)
              .submitLabel(.done)
              .onSubmit { model.refreshLiveActivityTitle() }
              .accessibilityIdentifier("recording.title")

            if let event = model.captureEvent {
              Label("\(event.title)の予定から録音しています", icon: .calendar)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }

            TextEditor(text: $model.recordingNote)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityLabel("録音中のメモ")
              .scrollContentBackground(.hidden)
              .overlay(alignment: .topLeading) {
                if model.recordingNote.isEmpty {
                  Text("メモを追加")
                    .font(MemoraTypography.body)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .padding(.horizontal, MemoraSpacing.xs)
                    .padding(.vertical, MemoraSpacing.sm)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
              }
          }
        case .transcript:
          RealtimeTranscriptView(service: model.realtimeTranscriber)
            .padding(.top, MemoraSpacing.xs)
        case .markers:
          ScrollView {
            if model.recordingMarkers.isEmpty {
              MemoraEmptyState(
                illustration: .minutes,
                title: "重要マークはありません",
                message: "旗のボタンで、あとから聞き返す位置を記録できます。"
              )
              .padding(.top, MemoraSpacing.lg)
            } else {
              RecordingMarkersView(markers: model.recordingMarkers, onDelete: model.removeRecordingMarker)
            }
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .id(section)
      .transition(.opacity)
      .animation(reduceMotion ? nil : MemoraMotion.control, value: section)
    }
  }

  enum Section: CaseIterable {
    case notes
    case transcript
    case markers

    var title: String {
      switch self {
      case .notes: "ノート"
      case .transcript: "文字起こし"
      case .markers: "重要マーク"
      }
    }
  }
}
