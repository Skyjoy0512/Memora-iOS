import SwiftUI

/// Asks whether to know this voice next time. For someone else the button only
/// works after the person says that they agreed.
struct VoiceMemoryView: View {
  @Environment(MemoraModel.self) private var model
  var request: VoiceMemoryRequest
  var onDone: () -> Void
  @State private var hasConsent = false
  @State private var isLearning = false
  @State private var errorMessage: String?
  @State private var learning: Task<Void, Never>?

  private var person: Person? { request.personID.flatMap { model.person(id: $0) } }
  private var isOwn: Bool { request.personID == nil }
  private var called: String { isOwn ? "自分" : "\(person?.name ?? "この人")さん" }

  var body: some View {
    ScrollView {
      VStack(spacing: MemoraSpacing.lg) {
        PersonAvatar(name: isOwn ? "自分" : person?.name ?? "", size: 120, photoData: person?.photoData)
          .padding(.top, MemoraSpacing.lg)
        VStack(spacing: MemoraSpacing.sm) {
          Text("次の録音からも、\n\(called)の声を見分けますか？")
            .memoraCalmTitle(26)
            .accessibilityAddTraits(.isHeader)
          Text(isOwn ? "自分の宿題だけを、タスクに入れられます。" : "名前を付ける手間がなくなります。")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)

        if !isOwn { consentCard }
        VStack(alignment: .leading, spacing: 0) {
          fact(.lock, "このiPhoneの中だけ", "バックアップにも、共有にも入りません")
          MemoraRowDivider()
          fact(.trash, "いつでも消せる", "設定の「声と人」から")
        }
        if let errorMessage {
          Text(errorMessage)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.danger)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.bottom, MemoraSpacing.section)
    }
    .background(MemoraPalette.background)
    .scrollBounceBehavior(.basedOnSize)
    .safeAreaInset(edge: .bottom, spacing: 0) { actions }
    .navigationTitle("\(called)の声")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .onDisappear { learning?.cancel() }
  }

  private var consentCard: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Button {
        hasConsent.toggle()
        InteractionFeedback.shared.send(.selection)
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          MemoraCheckCircle(isOn: hasConsent, size: 23)
          Text("\(called)に伝えて、いいと言われた")
            .font(MemoraTypography.body)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
        }
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(hasConsent ? .isSelected : [])
      .accessibilityIdentifier("voice.memory.consent")
      MemoraRowDivider()
      Text("声の特徴は、だれかを見分けられる情報です。本人がいやだと言ったら、すぐ消してください。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(MemoraSpacing.lg)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func fact(_ icon: MemoraIcon, _ title: String, _ detail: String) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: icon, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraIconMetrics.slot)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(title).font(MemoraTypography.body).foregroundStyle(MemoraPalette.textPrimary)
        Text(detail).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
      }
      .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .frame(minHeight: MemoraSpacing.rowDetailedHeight)
    .accessibilityElement(children: .combine)
  }

  private var actions: some View {
    let later = Button("今回だけ") {
      learning?.cancel()
      SpeakerNamingPreferences.markAsked(request.personID)
      onDone()
    }
    .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 52))
    let learnButton = Button { learn() } label: {
      Text(isLearning ? "覚えています…" : "見分ける").frame(maxWidth: .infinity)
    }
    .buttonStyle(MemoraButtonStyle(height: 52))
    .disabled(isLearning || (!isOwn && !hasConsent))
    .accessibilityIdentifier("voice.memory.learn")
    return ViewThatFits(in: .horizontal) {
      HStack(spacing: MemoraSpacing.md) { later; learnButton }
      VStack(spacing: MemoraSpacing.md) { learnButton; later }
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.md)
    .background(MemoraPalette.background)
  }

  private func learn() {
    guard !isLearning, isOwn || hasConsent else { return }
    isLearning = true
    errorMessage = nil
    let consentAt = Date.now
    learning = Task {
      defer { isLearning = false }
      do {
        try await model.rememberVoice(speakerID: request.speakerID, in: request.meetingID,
                                      personID: request.personID, consentAt: consentAt)
        SpeakerNamingPreferences.markAsked(request.personID)
        InteractionFeedback.shared.send(.success)
        onDone()
      } catch is CancellationError {
      } catch {
        InteractionFeedback.shared.send(.error)
        errorMessage = "この録音からは覚えられませんでした。声が重なっているか、短すぎるかもしれません。別の録音でもう一度できます。"
      }
    }
  }
}
