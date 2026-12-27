import SwiftUI

struct WebResearchSettingsView: View {
  var isSheetRoot = false
  @State private var hasKey = KeychainStore.has(WebResearchClient.keyName)

  var body: some View {
    MemoraForm {
      Section {
        HStack(alignment: .center, spacing: MemoraSpacing.md) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("自分から調べる")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("どこで見たかを、答えに出します")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
          Spacer(minLength: MemoraSpacing.sm)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.xxs)
            .background(MemoraPalette.selection, in: Capsule())
            .fixedSize(horizontal: true, vertical: false)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("自分から調べる、準備中")
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          Text("質問する時に Web を押すと調べます")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .textCase(nil)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          WebResearchKeyView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .key, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("自分のキーを使う")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("料金はキーの持ち主に請求されます")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
            Spacer(minLength: MemoraSpacing.sm)
            Text(hasKey ? "設定済み" : "未登録")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .accessibilityIdentifier("settings.webResearch.key")
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("足りない時")
        }
      }

      Section {
        HStack(alignment: .center, spacing: MemoraSpacing.sm) {
          Text("質問の前に毎回聞く")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.xxs)
            .background(MemoraPalette.selection, in: Capsule())
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("質問の前に毎回聞く、準備中")

        HStack(alignment: .center, spacing: MemoraSpacing.sm) {
          Text("見ないサイト")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.xxs)
            .background(MemoraPalette.selection, in: Capsule())
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("見ないサイト、準備中")
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("調べ方")
        }
      }

      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          ResearchWatchSettingsView()
        } label: {
          Text("調査テーマの監視")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        .memoraEnter()
      } footer: {
        Text("登録したテーマだけを、確認したときに検索します。自動検索はしません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .navigationTitle("Web検索")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton(!isSheetRoot)
    .memoraScreenEntrance()
    .onAppear { hasKey = KeychainStore.has(WebResearchClient.keyName) }
  }
}
