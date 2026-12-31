import SwiftUI

/// The words transcription should listen for and summaries should spell the
/// same way: company, product, service and people's names.
struct GlossaryView: View {
  @Environment(MemoraModel.self) private var model
  @State private var newTerm = ""
  @State private var isMailSuggestionsPresented = false
  @State private var gmail = GmailService.shared
  @FocusState private var isFieldFocused: Bool

  private var corrections: [String: String] {
    Dictionary(grouping: TranscriptCorrections.stored(), by: \.correct)
      .mapValues { $0.map(\.heard).joined(separator: "」「") }
  }

  var body: some View {
    let corrections = self.corrections
    let automatic = model.transcriptionVocabulary.filter { term in
      !model.glossaryTerms.contains { $0.caseInsensitiveCompare(term) == .orderedSame }
    }
    let trimmed = newTerm.trimmingCharacters(in: .whitespacesAndNewlines)

    MemoraForm {
      Section {
        Text("会社や製品の名前を入れておくと、文字起こしと要約で正しく書かれやすくなります。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .listRowBackground(Color.clear)
          .listRowSeparator(.hidden)
          .listRowInsets(EdgeInsets(top: MemoraSpacing.xs, leading: MemoraSpacing.screen,
                                    bottom: MemoraSpacing.sm, trailing: MemoraSpacing.screen))
          .memoraEnter()
      }

      Section {
        HStack(spacing: MemoraSpacing.md) {
          TextField("例: 株式会社メモラ", text: $newTerm)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .focused($isFieldFocused)
            .submitLabel(.done)
            .onSubmit(add)
          Button("追加", action: add)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(trimmed.isEmpty ? MemoraPalette.textSecondary : MemoraPalette.textPrimary)
            .disabled(trimmed.isEmpty)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .memoraEnter()
      }

      Section {
        if model.glossaryTerms.isEmpty {
          MemoraEmptyState(
            illustration: .glossary,
            title: "用語はまだありません",
            message: "社名や略語を登録すると、文字起こしで正しく書かれやすくなります。",
            verticalPadding: 0
          )
          .frame(maxWidth: .infinity)
          .listRowInsets(EdgeInsets(top: MemoraSpacing.xs, leading: 0,
                                    bottom: MemoraSpacing.xs, trailing: 0))
          .listRowBackground(Color.clear)
          .listRowSeparator(.hidden)
        } else {
          ForEach(model.glossaryTerms, id: \.self) { term in
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text(term)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              if let heard = corrections[term] {
                Text("「\(heard)」と聞こえた時に直します")
                  .font(MemoraTypography.secondary)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
              .frame(minHeight: MemoraSpacing.touchTarget)
              // A named action, so it reads 削除 rather than the system's
              // untranslated label.
              .swipeActions {
                Button("削除", icon: .trash, role: .destructive) {
                  model.removeGlossaryTerm(term)
                }
              }
          }
        }
      } header: {
        MemoraFormHeader {
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            Text("用語")
            Spacer(minLength: MemoraSpacing.sm)
            Text("\(model.glossaryTerms.count)語")
 .font(MemoraTypography.metadata)
 .foregroundStyle(MemoraPalette.textSecondary)
 .accessibilityLabel("\(model.glossaryTerms.count)語")
          }
        }
      }

      Section {
        mailRow
      } footer: {
        MemoraFormFooter {
        Text("「人物」と「フォルダ」の名前も、いっしょに使います。")

        }
      }

      if !automatic.isEmpty {
        Section {
          Text(automatic.joined(separator: "、"))
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        } header: {
          MemoraFormHeader {
            Text("自動で使う名前")
          }
        } footer: {
          MemoraFormFooter {
          Text("「人物」と「フォルダ」に登録した名前も一緒に使います。")

          }
        }
      }
    }
    .navigationTitle("用語集")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false, placement: .primaryAction) {
        ToolbarIconButton("用語を追加", icon: .plus) {
          isFieldFocused = true
        }
      }
    }
    .sheet(isPresented: $isMailSuggestionsPresented) {
      GlossaryMailSuggestionsView()
    }
  }

  @ViewBuilder
  private var mailRow: some View {
    let content = HStack(spacing: MemoraSpacing.md) {
      Image(icon: .envelope, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraIconMetrics.slot)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text("メールから候補を集める")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text("よく出てくる名前を、iPhoneの中で探します")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: MemoraSpacing.sm)
    }
    .memoraFormRow()
    .memoraEnter()

    if gmail.isConnected {
      Button {
        isMailSuggestionsPresented = true
      } label: {
        MemoraMenuRowContent {
          content
        }
      }
      .buttonStyle(MemoraRowButtonStyle())
    } else {
      MemoraMenuLink {
        GmailSettingsView()
      } label: {
        content
      }
    }
  }

  private func add() {
    let trimmed = newTerm.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    if model.addGlossaryTerm(trimmed) {
      newTerm = ""
    }
    isFieldFocused = true
  }
}
