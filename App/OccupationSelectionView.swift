import SwiftUI

struct OccupationSelectionView: View {
  @Environment(MemoraModel.self) private var model
  @State private var query = ""
  @State private var showsSearch = false
  @FocusState private var searchFocused: Bool

  var body: some View {
    @Bindable var model = model
    let matching = OccupationCatalog.matching(query)
    let selected = model.occupationProfile.orderedIDs.compactMap { OccupationCatalog.occupation($0) }

    MemoraForm {
      if showsSearch || !query.isEmpty {
        Section {
          HStack(spacing: MemoraSpacing.sm) {
            Image(icon: .magnifyingglass, size: 19)
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityHidden(true)
            TextField("仕事を検索", text: $query)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .focused($searchFocused)
              .submitLabel(.search)
            if !query.isEmpty {
              Button {
                query = ""
              } label: {
                Image(icon: .xmark, size: 16)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              }
              .buttonStyle(.plain)
              .accessibilityLabel("検索を消す")
            }
          }
          .frame(minHeight: MemoraSpacing.touchTarget)
        }
      }

      if matching.isEmpty {
        Section {
          MemoraEmptyState(
            illustration: .search,
            title: "見つかりませんでした",
            message: "別の語句で検索してください。"
          )
          .listRowBackground(Color.clear)
          .listRowSeparator(.hidden)
        }
      } else {
        ForEach(OccupationCatalog.categories) { category in
          let items = matching.filter { $0.categoryID == category.id }
          if !items.isEmpty {
            Section {
              ForEach(items) { occupation in
                Toggle(occupation.title, isOn: Binding {
                  model.occupationProfile.selectedOccupationIDs.contains(occupation.id)
                } set: { model.setOccupation(occupation.id, selected: $0) })
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .tint(MemoraPalette.action)
                .memoraEnter()
              }
            } header: {
              MemoraFormHeader {
                HStack(spacing: MemoraSpacing.sm) {
                  MemoraOccupationIcon(categoryID: category.id, fallback: category.icon, size: 24)
                    .memoraDrawIn()
                  Text(category.title)
                    .font(MemoraTypography.secondary.weight(.semibold))
                    .foregroundStyle(MemoraPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                  Spacer(minLength: MemoraSpacing.sm)
                }
                .accessibilityAddTraits(.isHeader)
                .memoraEnter()
              }
            }
          }
        }
      }

      if !selected.isEmpty || !model.followsOccupationSummaryTemplates {
        Section {
          if !selected.isEmpty {
            let options = selected.map { occupation in
              MemoraMenuPickerOption(value: Optional(occupation.id), title: occupation.title)
            }
            MemoraMenuPicker(
              title: "主な仕事・活動",
              selection: Binding(
                get: { model.occupationProfile.primaryOccupationID },
                set: { model.setPrimaryOccupation($0) }
              ),
              options: options)
            ForEach(selected) { occupation in
              HStack(spacing: MemoraSpacing.sm) {
                Text(occupation.title)
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Spacer(minLength: MemoraSpacing.sm)
                Button("選択を外す", icon: .xmark) {
                  model.setOccupation(occupation.id, selected: false)
                }
                .labelStyle(.iconOnly)
                .accessibilityLabel("\(occupation.title)の選択を外す")
              }
              .frame(minHeight: MemoraSpacing.touchTarget)
            }
          }
          LabeledContent(model.followsOccupationSummaryTemplates ? "基本のテンプレート" : "手動指定のテンプレート",
                         value: model.defaultSummaryChoice.title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          if !model.followsOccupationSummaryTemplates {
            Button("仕事・活動に合う形式に切り替える") { model.useOccupationSummaryTemplates() }
              .font(MemoraTypography.body)
              .frame(minHeight: MemoraSpacing.touchTarget)
          }
          MemoraMenuLink(dividerLeadingInset: 0) {
            SummaryStyleSettingsView()
          } label: {
            Text("要約のしかたを調整")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
        } header: {
          MemoraFormHeader {
            SettingsSectionTitle("選んだ仕事・活動")
          }
        }
      }

      Section {
        TextField("仕事・活動を自由に入力", text: $model.occupationProfile.customOccupationName)
          .font(MemoraTypography.body)
          .onChange(of: model.occupationProfile.customOccupationName) { _, _ in
            model.occupationProfile.updatedAt = .now
          }
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("その他")
        }
      } footer: {
        MemoraFormFooter {
        Text(model.followsOccupationSummaryTemplates
          ? "職業を選ぶだけで基本の形式が変わります。用途・記録内容を優先し、過去の要約は変更しません。"
          : "手動で選んだ形式を優先しています。職業を変えても、この指定は上書きしません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)

        }
      }
    }
    .navigationTitle("仕事・活動")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false, placement: .primaryAction) {
        ToolbarIconButton("仕事を検索", icon: .magnifyingglass) {
          showsSearch.toggle()
          if showsSearch { searchFocused = true }
        }
      }
    }
  }
}
