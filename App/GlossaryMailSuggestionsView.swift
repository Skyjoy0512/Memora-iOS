import SwiftUI

/// Words gathered from the person's mail, to add to the glossary with a tap.
/// Likely ones start checked; nothing is added until the person confirms.
struct GlossaryMailSuggestionsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var candidates: [GlossaryCandidate]?
  @State private var selected: Set<String> = []
  @State private var errorMessage: String?

  var body: some View {
    NavigationStack {
      Group {
        if let candidates {
          if candidates.isEmpty {
            MemoraEmptyState(
              illustration: .tasks,
              title: "新しい候補はありません",
              message: "よく出てくる名前や用語は、すでに登録されています。"
            )
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
          } else {
            list(candidates)
          }
        } else if let errorMessage {
          MemoraEmptyState(
            illustration: .error,
            title: "メールを読めませんでした",
            message: LocalizedStringKey(errorMessage),
            actionTitle: "もう一度試す",
            actionIcon: .arrowClockwise
          ) { Task { await load() } }
          .listRowBackground(Color.clear)
          .listRowSeparator(.hidden)
        } else {
          VStack(spacing: 12) {
            MemoraSpinner(color: MemoraPalette.textSecondary)
            Text("最近のメールから候補を集めています…")
              .font(.subheadline)
              .foregroundStyle(.secondary)
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
      .navigationTitle("メールから追加")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("\(selected.count)件を追加") {
            model.addGlossaryTerms((candidates ?? []).map(\.term).filter(selected.contains))
            dismiss()
          }
          .disabled(selected.isEmpty)
        }
      }
      .task { await load() }
    }
  }

  private func list(_ candidates: [GlossaryCandidate]) -> some View {
    MemoraForm {
      Section {
        ForEach(candidates) { candidate in
          Button {
            if selected.contains(candidate.term) {
              selected.remove(candidate.term)
            } else {
              selected.insert(candidate.term)
            }
          } label: {
            HStack(spacing: MemoraSpacing.md) {
              VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                Text(candidate.term)
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text("\(candidate.kind.rawValue) · \(candidate.count)件のメール")
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
              }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
              Spacer(minLength: 0)
              if selected.contains(candidate.term) {
                Image(icon: .checkmark, size: 20)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .accessibilityHidden(true)
              }
            }
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(selected.contains(candidate.term) ? .isSelected : [])
        }
      } header: {
        MemoraFormHeader {
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            SettingsSectionTitle("候補")
            Spacer(minLength: MemoraSpacing.sm)
            Text("\(selected.count)件")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          .textCase(nil)
        }
      } footer: {
        Text("最近送ったメールの宛先と、送受信したメールの件名・冒頭から集めました。端末内で調べ、AIには送っていません。")
      }
    }
  }

  private func load() async {
    errorMessage = nil
    do {
      let found = try await model.glossaryCandidatesFromMail()
      candidates = found
      // People written to and companies are likely right; terms need a look.
      selected = Set(found.filter { $0.kind != .term || $0.count >= 3 }.map(\.term))
    } catch {
      errorMessage = error.localizedDescription
    }
  }
}
