import PhotosUI
import SwiftUI

/// Edits the picture and name shown on Settings and each tab's top-right
/// button, and keeps the account and plan controls that belong to the profile
/// in the same destination.
struct ProfileEditorView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isStickerInputActive = false
  @State private var isPhotoPickerPresented = false
  @State private var photoItem: PhotosPickerItem?
  @State private var isPhotoLoading = false
  @State private var editingPhoto: PhotoEditRequest?
  @State private var saveFailed = false
  @State private var isSignOutConfirmationPresented = false
  @State private var isAccountDeletionPresented = false
  @State private var isPlanPresented = false
  @State private var isAuthPresented = false

  private var profile: UserProfile { model.profile }

  var body: some View {
    @Bindable var profile = profile

    MemoraForm {
      Section {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          Text(displayName)
            .memoraCalmTitle(28)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
          HStack(alignment: .bottom, spacing: MemoraSpacing.md) {
            Group {
              if profile.avatar != nil {
                ProfileAvatar(profile: profile, size: 64)
              } else {
                MemoraFaceView(face: MemoraFaceBook.shared.face(for: faceName), size: 64, isIdle: true)
                  .memoraNod()
              }
            }
            .accessibilityHidden(true)
            Spacer(minLength: 0)
            Button {
              isStickerInputActive = true
            } label: {
              Text("顔を変える")
                .font(MemoraTypography.rowTitle)
                .foregroundStyle(MemoraPalette.actionLabel)
                .padding(.horizontal, MemoraSpacing.lg)
                .frame(minHeight: MemoraSpacing.touchTarget)
                .background(MemoraPalette.action, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint("ミー文字・絵文字や写真から選べます")

            // Kept in the layout (not hidden) so it can own the keyboard.
            StickerInputField(isActive: $isStickerInputActive) { image in
              saveFailed = !profile.setAvatar(image, kind: .sticker)
              isStickerInputActive = false
            }
            .frame(width: 1, height: 1)
            .opacity(0.01)
          }
        }
        .padding(MemoraSpacing.xl)
        .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
        .memoraToneContents(.suna)
        .memoraEnter()
        .listRowBackground(MemoraToneFill(tone: .suna))
        .listRowSeparator(.hidden)
      }

      Section {
        HStack(spacing: MemoraSpacing.md) {
          Text("名前")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          TextField("表示する名前", text: $profile.name)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .textContentType(.name)
            .submitLabel(.done)
            .multilineTextAlignment(.trailing)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .memoraEnter()
      }

      Section {
        Button("ミー文字・絵文字を選ぶ", icon: .faceSmiling, size: 22) {
          isStickerInputActive = true
        }
        .memoraEnter()

        Button("写真を選ぶ", icon: .photo, size: 22) {
          isPhotoPickerPresented = true
        }
        .disabled(isPhotoLoading)
        .memoraEnter()

        if profile.avatarKind == .photo {
          Button("写真を編集", icon: .crop, size: 22) {
            if let data = profile.sourcePhoto() ?? profile.avatar?.pngData() {
              editingPhoto = PhotoEditRequest(data: data)
            }
          }
        }

        if profile.avatarKind != .none {
          Button("写真を削除", icon: .trash, size: 22, role: .destructive) {
            profile.removeAvatar()
          }
        }
      } footer: {
        MemoraFormFooter {
        if profile.avatarKind == .sticker {
          Text("ミー文字は、絵文字キーボードの左端にあるステッカーから選べます。出てこないときは、iPhoneの「設定」>「一般」>「キーボード」で「ミー文字ステッカー」をオンにしてください。")
        }

        }
      }

      if profile.avatarKind == .sticker {
        Section {
          backgroundPicker(selection: $profile.background)
        } header: {
          MemoraFormHeader {
            Text("背景")
          }
        }
      }

      accountSection
      planSection
    }
    .navigationTitle("プロフィール")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .photosPicker(isPresented: $isPhotoPickerPresented, selection: $photoItem, matching: .images)
    .loadsSelectedPhoto($photoItem, isLoading: $isPhotoLoading) { data in
      editingPhoto = PhotoEditRequest(data: data)
    }
    .sheet(item: $editingPhoto) { request in
      PhotoEditorView(source: request.data, lockedAspect: .square) { edited in
        guard let image = UIImage(data: edited) else { return }
        saveFailed = !profile.setAvatar(image, kind: .photo, sourcePhoto: request.data)
      }
    }
    .sheet(isPresented: $isPlanPresented) {
      PaywallView()
    }
    .sheet(isPresented: $isAuthPresented) {
      AuthView(showsClose: false)
    }
    .confirmationDialog("サインアウトしますか？", isPresented: $isSignOutConfirmationPresented, titleVisibility: .visible) {
      Button("サインアウト", role: .destructive) {
        if model.account?.provider == .chatGPT || model.isChatGPTSignedIn {
          Task { await model.signOutOfChatGPT() }
        } else {
          model.signOut()
        }
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("このiPhoneの録音とノートはそのまま残ります。")
    }
    .confirmationDialog("アカウントを削除しますか？", isPresented: $isAccountDeletionPresented, titleVisibility: .visible) {
      Button("削除", role: .destructive) {
        model.deleteAccount()
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("アカウントと同期データを削除します。取り消せません。")
    }
    .alert("写真を保存できませんでした", isPresented: $saveFailed) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("空き容量を確認して、もう一度お試しください。")
    }
    .interactionFeedback(.selection, trigger: profile.avatar)
  }

  private var displayName: String {
    let trimmed = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? "自分" : trimmed
  }

  private var faceName: String {
    let trimmed = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? "あなた" : trimmed
  }

  private var accountSection: some View {
    Section {
      if let account = model.account {
        HStack(spacing: MemoraSpacing.md) {
          Image(icon: .personCropCircle, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraIconMetrics.slot)
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text("サインイン")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("\(account.displayName) · \(account.email)")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: MemoraSpacing.sm)
          Text(account.provider.label)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .memoraFormRow()
        .frame(minHeight: MemoraSpacing.touchTarget)
        .memoraEnter()

        Button("サインアウト", icon: .rectanglePortraitAndArrowRight, size: 22) {
          isSignOutConfirmationPresented = true
        }

        if model.isSignedIn {
          Button("アカウントを削除", icon: .personCropCircleBadgeXmark, size: 22, role: .destructive) {
            isAccountDeletionPresented = true
          }
        }
      } else if model.isChatGPTSignedIn {
        Button("ChatGPTの連携を解除", icon: .rectanglePortraitAndArrowRight, size: 22) {
          isSignOutConfirmationPresented = true
        }
        .memoraEnter()
      } else {
        Button {
          isAuthPresented = true
        } label: {
          MemoraMenuRowContent {
            HStack(spacing: MemoraSpacing.md) {
              Image(icon: .personCropCircle, size: 22)
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(width: MemoraIconMetrics.slot)
                .accessibilityHidden(true)
              Text("サインイン")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              Text("このiPhoneのみ")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityHint("サインイン情報はこのiPhoneに保存されます。クラウド同期は未接続です。クラウドAIのAPIキーは「使うAI」で設定できます。")
        .memoraEnter()
      }
    } header: {
      MemoraFormHeader {
        Text("アカウント")
      }
    } footer: {
      MemoraFormFooter {
      if let failure = model.chatGPTSignInFailureMessage {
        Text(failure)
 .foregroundStyle(MemoraPalette.danger)
      }

      }
    }
  }

  private var planSection: some View {
    Section {
      Button {
        isPlanPresented = true
      } label: {
        MemoraMenuRowContent {
          SettingsValue(title: "プラン", value: model.planName, icon: .crown, valueRole: .body)
        }
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityLabel("プラン、\(model.planName)")
      .memoraEnter()

      MemoraMenuLink {
        AICreditsView()
      } label: {
        SettingsValue(title: "AIクレジット", value: model.memoraCreditStatus,
                      icon: .brain, valueRole: .body)
      }
      .memoraEnter()

      MemoraMenuLink {
        LicenseActivationView()
      } label: {
        SettingsValue(title: "法人ライセンス", value: model.activeLicense?.company ?? "未登録",
                      icon: .building2Fill, valueRole: .body)
      }
      .memoraEnter()

      if model.hasTeamPlan {
        MemoraMenuLink {
          TeamSharesView()
        } label: {
          SettingsValue(
            title: "チーム共有",
            value: model.cloudSharing.receivedItems.isEmpty ? "なし" : "\(model.cloudSharing.receivedItems.count)件",
            icon: .person3,
            valueRole: .body
          )
        }
      } else {
        Button {
          isPlanPresented = true
        } label: {
          MemoraMenuRowContent {
            SettingsValue(title: "チーム共有", value: "プラン条件あり",
                          icon: .person3, valueRole: .body)
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
      }
    } header: {
      MemoraFormHeader {
        Text("プランと利用状況")
      }
    } footer: {
      MemoraFormFooter {
      Text("購入は未接続です。プランの変更は端末の設定のみで、課金されません。")

      }
    }
  }

  private func backgroundPicker(selection: Binding<AvatarBackground>) -> some View {
    HStack(spacing: 0) {
      ForEach(AvatarBackground.allCases) { option in
        Button {
          withAnimation(reduceMotion ? nil : .snappy) {
            selection.wrappedValue = option
          }
        } label: {
          Circle()
            .fill(option.gradient)
            .frame(width: 32, height: 32)
            .padding(MemoraSpacing.xs)
            .overlay {
              if selection.wrappedValue == option {
                Circle().strokeBorder(.tint, lineWidth: 2.5)
              }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.label)
        .accessibilityAddTraits(selection.wrappedValue == option ? .isSelected : [])
      }
    }
  }
}
