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
        VStack(spacing: 12) {
          Button {
            isStickerInputActive = true
          } label: {
            ProfileAvatar(profile: profile, size: 132)
              .overlay(alignment: .bottomTrailing) {
                Image(icon: .faceSmilingFill, size: 20)
                  .foregroundStyle(MemoraPalette.actionLabel)
                  .frame(width: 38, height: 38)
                  .background(MemoraPalette.action, in: Circle())
                  .overlay { Circle().stroke(MemoraPalette.background, lineWidth: 3) }
              }
          }
          .buttonStyle(.plain)
          .accessibilityLabel("ミー文字・絵文字を選ぶ")

          // Kept in the layout (not hidden) so it can own the keyboard.
          StickerInputField(isActive: $isStickerInputActive) { image in
            saveFailed = !profile.setAvatar(image, kind: .sticker)
            isStickerInputActive = false
          }
          .frame(width: 1, height: 1)
          .opacity(0.01)
        }
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
      }

      Section {
        TextField("表示する名前", text: $profile.name)
          .textContentType(.name)
          .submitLabel(.done)
      } header: { SettingsSectionTitle("名前") }

      Section {
        Button("ミー文字・絵文字を選ぶ", icon: .faceSmiling) {
          isStickerInputActive = true
        }

        Button("写真を選ぶ", icon: .photoOnRectangle) {
          isPhotoPickerPresented = true
        }
        .disabled(isPhotoLoading)

        if profile.avatarKind == .photo {
          Button("写真を編集", icon: .crop) {
            if let data = profile.sourcePhoto() ?? profile.avatar?.pngData() {
              editingPhoto = PhotoEditRequest(data: data)
            }
          }
        }

        if profile.avatarKind != .none {
          Button("写真を削除", icon: .trash, role: .destructive) {
            profile.removeAvatar()
          }
        }
      } header: {
        SettingsSectionTitle("写真")
      } footer: {
        Text("ミー文字は、絵文字キーボードの左端にあるステッカーから選べます。出てこないときは、iPhoneの「設定」>「一般」>「キーボード」で「ミー文字ステッカー」をオンにしてください。")
      }

      if profile.avatarKind == .sticker {
        Section {
          backgroundPicker(selection: $profile.background)
        } header: { SettingsSectionTitle("背景") }
      }

      accountSections
      planSections
    }
    .navigationTitle("プロフィール")
    .navigationBarTitleDisplayMode(.inline)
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
      Button("キャンセル", role: .cancel) {}
    } message: {
      Text("このiPhoneの録音と議事録はそのまま残ります。")
    }
    .confirmationDialog("アカウントを削除しますか？", isPresented: $isAccountDeletionPresented, titleVisibility: .visible) {
      Button("削除", role: .destructive) {
        model.deleteAccount()
      }
      Button("キャンセル", role: .cancel) {}
    } message: {
      Text("アカウントと同期データを削除します。取り消せません。")
    }
    .alert("写真を保存できませんでした", isPresented: $saveFailed) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("iPhoneの空き容量を確認して、もう一度お試しください。")
    }
    .interactionFeedback(.selection, trigger: profile.avatar)
  }

  private var accountSections: some View {
    Group {
      Section {
        if let account = model.account {
          LabeledContent {
            Text(account.provider.label)
              .foregroundStyle(.secondary)
          } label: {
            Label {
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(account.displayName)
                  .font(.body.weight(.medium))
                Text(account.email)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(.secondary)
              }
            } icon: {
              SettingsIcon(icon: .personCropCircleFill)
            }
          }

          Button {
            isSignOutConfirmationPresented = true
          } label: {
            SettingsLabel("サインアウト", icon: .rectanglePortraitAndArrowRight)
          }
        } else if model.isChatGPTSignedIn {
          Button("ChatGPTの連携を解除", icon: .rectanglePortraitAndArrowRight) {
            isSignOutConfirmationPresented = true
          }
        } else {
          Button {
            isAuthPresented = true
          } label: {
            SettingsValue(title: "サインイン / 新規登録", value: "このiPhoneのみ", icon: .personBadgeKey)
          }
        }
      } header: {
        SettingsSectionTitle("アカウント")
      } footer: {
        Text(model.chatGPTSignInFailureMessage ?? "サインイン情報はこのiPhoneに保存されます。クラウド同期は未接続です。クラウドAIのAPIキーは「使うAI」で設定できます。")
      }

      if model.isSignedIn {
        Section {
          Button("アカウントを削除", icon: .personCropCircleBadgeXmark, role: .destructive) {
            isAccountDeletionPresented = true
          }
        } footer: {
          Text("アカウントと同期データを削除します。このiPhoneに保存した録音は残ります。")
        }
      }
    }
  }

  private var planSections: some View {
    Section {
      Button {
        isPlanPresented = true
      } label: {
        SettingsValue(title: "プラン", value: model.planName, icon: .crownFill)
      }

      NavigationLink {
        AICreditsView()
      } label: {
        SettingsValue(title: "AIクレジット", value: model.memoraCreditStatus, icon: .sparklesRectangleStack)
      }

      NavigationLink {
        LicenseActivationView()
      } label: {
        SettingsValue(title: "法人ライセンス", value: model.activeLicense?.company ?? "未登録", icon: .building2Fill)
      }

      if model.hasTeamPlan {
        NavigationLink {
          TeamSharesView()
        } label: {
          SettingsValue(
            title: "チーム共有",
            value: model.cloudSharing.receivedItems.isEmpty ? "なし" : "\(model.cloudSharing.receivedItems.count)件",
            icon: .person3Fill
          )
        }
      } else {
        Button {
          isPlanPresented = true
        } label: {
          SettingsValue(title: "チーム共有", value: "プラン条件あり・共有にはiCloud設定が必要", icon: .person3Fill)
        }
      }
    } header: {
      SettingsSectionTitle("プランと利用状況")
    } footer: {
      Text("購入は未接続です。プランの変更は端末の設定のみで、課金されません。")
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
