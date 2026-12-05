import SwiftUI

struct EditorDraftProtection: ViewModifier {
  @Environment(\.dismiss) private var dismiss
  var key: String
  var fields: [EditorDraftField]
  var ready: Bool
  @Binding var cancels: Bool
  var completed: Bool
  /// An older key for the same draft. Pages used to key their draft by the
  /// record's `updatedAt`, so a readable copy that still matches the original
  /// baseline is moved to the stable key before editing starts.
  var legacyKey: String? = nil
  /// Written by the screen after an autosave. Moving it rebases this modifier
  /// without restoring the binding, which would move the caret.
  var checkpoint: Binding<[String: String]?>? = nil
  /// Set once the draft has been read (or found absent) and editing may begin.
  var restored: Binding<Bool>? = nil
  /// Pages refuse a readable draft whose baseline no longer matches instead of
  /// silently replacing it with the editor's first edit.
  var rejectsConflictingDrafts = false
  /// Set by a screen whose commit deletes the draft in the same SQLite write.
  /// The modifier must not clear that key again on checkpoint or completion,
  /// or a newer draft written after the commit could be removed.
  var draftRemovedByCommit: Binding<Bool>? = nil
  /// Field names whose surrounding whitespace is not an edit. Normalizing only
  /// the comparison keeps the binding (and therefore marked text and the caret)
  /// untouched while preventing a duplicate draft.
  var normalizesWhitespaceIn: Set<String> = []
  @State private var baseline: [String: String]?
  @State private var loadedKey: String?
  @State private var confirmsDiscard = false
  @State private var draftError = false
  @Environment(MemoraModel.self) private var model

  private var values: [String: String] { Self.snapshot(of: fields) }
  private var committedDraftRemoved: Bool { draftRemovedByCommit?.wrappedValue ?? false }
  private var isDirty: Bool {
    guard let baseline else { return false }
    return comparable(baseline) != comparable(values)
  }

  func body(content: Content) -> some View {
    content
      .interactiveDismissDisabled(isDirty)
      .onAppear { prepare() }
      .onDisappear {
        if completed, let loadedKey, !committedDraftRemoved { DraftStore.clear(loadedKey) }
      }
      .onChange(of: ready) { _, _ in prepare() }
      .onChange(of: values) { _, value in
        guard let baseline, loadedKey == key, !completed else { return }
        if comparable(value) == comparable(baseline) { DraftStore.clear(key); return }
        saveDraft(baseline: baseline, values: value)
      }
      .onChange(of: completed) { _, done in
        if done, let loadedKey, !committedDraftRemoved { DraftStore.clear(loadedKey) }
      }
      .onChange(of: key) { _, _ in dismiss() }
      .onChange(of: checkpoint?.wrappedValue) { _, newValue in
        guard let newValue else { return }
        rebase(to: newValue)
      }
      .onChange(of: cancels) { _, requested in
        guard requested else { return }
        cancels = false
        if isDirty { confirmsDiscard = true } else { dismiss() }
      }
      .confirmationDialog("変更を破棄しますか？", isPresented: $confirmsDiscard, titleVisibility: .visible) {
        Button("変更を破棄", role: .destructive) {
          if let loadedKey { DraftStore.clear(loadedKey) }
          dismiss()
        }
        Button("編集を続ける", role: .cancel) {}
      }
      .alert("下書きを保存できませんでした", isPresented: $draftError) {
        Button("編集を続ける", role: .cancel) {}
      } message: { Text("入力はこの画面に残っています。閉じる前に保存してください。") }
  }

  static func snapshot(of fields: [EditorDraftField]) -> [String: String] {
    Dictionary(uniqueKeysWithValues: fields.map { ($0.name, $0.value) })
  }

  /// Compares values the way the owning screen considers a change. For a page
  /// title, surrounding whitespace is not an edit; comparing a decoded copy
  /// avoids writing a normalized title back into the active editor.
  private func comparable(_ values: [String: String]) -> [String: String] {
    guard !normalizesWhitespaceIn.isEmpty else { return values }
    var result = values
    for name in normalizesWhitespaceIn {
      guard let encoded = result[name],
            let data = encoded.data(using: .utf8),
            let text = try? JSONDecoder().decode(String.self, from: data),
            let normalized = try? JSONEncoder().encode(text.trimmingCharacters(in: .whitespacesAndNewlines))
      else { continue }
      result[name] = String(decoding: normalized, as: UTF8.self)
    }
    return result
  }

  private func prepare() {
    guard ready, loadedKey == nil else { return }
    let initial = values
    restored?.wrappedValue = false
    do {
      let envelope = try loadDraft(initial: initial)
      baseline = initial
      loadedKey = key
      if let restoredValues = envelope?.restored(matching: initial) {
        for field in fields { if let value = restoredValues[field.name] { field.restore(value) } }
      }
      restored?.wrappedValue = true
    } catch {
      model.persistenceFailureMessage = error.localizedDescription
      dismiss()
    }
  }

  /// Reads the stable draft first. When it is absent, a readable legacy draft
  /// is moved across only if its baseline still matches this editor's starting
  /// text. An unreadable or mismatched copy is refused rather than overwritten.
  private func loadDraft(initial: [String: String]) throws -> EditorDraftEnvelope? {
    if let text = try DraftStore.readAll([key])[key] {
      let envelope = try decode(text)
      if rejectsConflictingDrafts, envelope.restored(matching: initial) == nil {
        throw DraftRecoveryFailure.conflicting
      }
      return envelope
    }
    guard let legacyKey, legacyKey != key else { return nil }
    switch DraftStore.read(legacyKey) {
    case .absent:
      return nil
    case .unreadable:
      throw DraftStore.Failure.unreadable
    case .text(let text):
      let envelope = try decode(text)
      guard envelope.restored(matching: initial) != nil else { throw DraftRecoveryFailure.conflicting }
      try DraftStore.saveAndWait(text, key: key)
      DraftStore.clear(legacyKey, matching: text)
      return envelope
    }
  }

  private func decode(_ text: String) throws -> EditorDraftEnvelope {
    guard let data = text.data(using: .utf8),
          let decoded = try? JSONDecoder().decode(EditorDraftEnvelope.self, from: data) else {
      throw DraftStore.Failure.unreadable
    }
    return decoded
  }

  private func saveDraft(baseline: [String: String], values: [String: String]) {
    do {
      let data = try JSONEncoder().encode(EditorDraftEnvelope(baseline: baseline, values: values))
      try DraftStore.saveAndWait(String(decoding: data, as: UTF8.self), key: key)
    } catch { draftError = true }
  }

  /// A successful autosave becomes the new baseline. A newer edit that arrived
  /// while the write was in flight keeps its text and is written again against
  /// the saved baseline instead of being replaced by it.
  private func rebase(to newBaseline: [String: String]) {
    guard loadedKey == key, !completed else { return }
    baseline = newBaseline
    if comparable(values) == comparable(newBaseline) {
      if !committedDraftRemoved { DraftStore.clear(key) }
    } else {
      saveDraft(baseline: newBaseline, values: values)
    }
  }
}

private enum DraftRecoveryFailure: LocalizedError {
  case conflicting

  var errorDescription: String? {
    "この画面の下書きが保存済みの内容と一致しないため、上書きを止めています。画面を閉じて、もう一度開いてください。"
  }
}

extension View {
  func protectsEditorDraft(key: String, fields: [EditorDraftField], ready: Bool = true,
                           cancels: Binding<Bool>, completed: Bool,
                           legacyKey: String? = nil,
                           checkpoint: Binding<[String: String]?>? = nil,
                           restored: Binding<Bool>? = nil,
                           rejectsConflictingDrafts: Bool = false,
                           draftRemovedByCommit: Binding<Bool>? = nil,
                           normalizesWhitespaceIn: Set<String> = []) -> some View {
    modifier(EditorDraftProtection(key: key, fields: fields, ready: ready, cancels: cancels, completed: completed,
      legacyKey: legacyKey, checkpoint: checkpoint, restored: restored,
      rejectsConflictingDrafts: rejectsConflictingDrafts,
      draftRemovedByCommit: draftRemovedByCommit,
      normalizesWhitespaceIn: normalizesWhitespaceIn))
  }
}
