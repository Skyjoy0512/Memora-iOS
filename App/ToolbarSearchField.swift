import SwiftUI

/// The search field a screen opens from its toolbar's search button. It sits
/// under the navigation bar only while searching, so the list keeps the whole
/// screen the rest of the time.
struct ToolbarSearchField: View {
  @Binding var text: String
  @Binding var isPresented: Bool
  var prompt: String
  var selection: (count: Int, cancel: () -> Void)? = nil

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @FocusState private var isFocused: Bool

  var body: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .trailing, spacing: MemoraSpacing.sm))
      : AnyLayout(HStackLayout(spacing: MemoraSpacing.md))
    layout {
      HStack(spacing: MemoraSpacing.sm) {
        Image(icon: .magnifyingglass, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textSecondary)
          .accessibilityHidden(true)

        TextField("", text: $text, prompt: Text(typeSize.isAccessibilitySize ? "検索" : prompt)
          .foregroundStyle(MemoraPalette.textSecondary))
          .focused($isFocused)
          .submitLabel(.search)
          .autocorrectionDisabled()
          .textInputAutocapitalization(.never)
          .accessibilityLabel(prompt)
          .accessibilityIdentifier("collection.search.input")
          .disabled(selection != nil)
          .onSubmit { isFocused = false }

        if let selection {
          Text("\(selection.count)件を選択")
            .font(MemoraTypography.secondary.weight(.medium))
            .lineLimit(1)
        } else if !text.isEmpty {
          MemoraIconButton("検索語を消去", icon: .xmarkCircleFill) {
            text = ""
            isFocused = true
          }
        }
      }
      .padding(.horizontal, MemoraSpacing.md)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .background(MemoraPalette.selection, in: Capsule())

      Button(action: close) {
        Text("キャンセル")
          .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .accessibilityIdentifier("collection.search.cancel")
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.sm)
    .background(MemoraPalette.background)
    .preservesComposerFocus()
    .onAppear { isFocused = true }
    .onChange(of: selection != nil) { _, selecting in
      if selecting { isFocused = false }
    }
    .onChange(of: text) { previous, current in
      if isPresented, !previous.isEmpty, current.isEmpty { isFocused = true }
    }
  }

  /// Closing also clears the query, so the screen returns to its full list.
  private func close() {
    if let selection {
      selection.cancel()
      return
    }
    isFocused = false
    withAnimation(reduceMotion ? nil : MemoraMotion.control) {
      text = ""
      isPresented = false
    }
  }
}

/// While searching, the field replaces the navigation bar and the model is told,
/// so the tab bar and Ask AI step aside and the search reads as its own screen.
private struct ToolbarSearchModifier: ViewModifier {
  @Environment(MemoraModel.self) private var model
  @Binding var text: String
  @Binding var isPresented: Bool
  var prompt: String
  var selection: (count: Int, cancel: () -> Void)?

  func body(content: Content) -> some View {
    content
      .scrollDismissesKeyboard(.interactively)
      .toolbar(isPresented ? .hidden : .visible, for: .navigationBar)
      .safeAreaInset(edge: .top, spacing: 0) {
        if isPresented {
          ToolbarSearchField(text: $text, isPresented: $isPresented, prompt: prompt, selection: selection)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
      }
      .onChange(of: isPresented) { _, presented in
        model.isSearchActive = presented
      }
      // Switching tabs clears the flag; the search it belonged to closes too.
      .onChange(of: model.isSearchActive) { _, active in
        guard !active, isPresented else { return }
        text = ""
        isPresented = false
      }
  }
}

extension View {
  /// Shows `ToolbarSearchField` in place of the navigation bar while
  /// `isPresented`. The screen puts the button that sets it in its own toolbar,
  /// so the items keep the order that screen chose.
  func toolbarSearch(
    text: Binding<String>, isPresented: Binding<Bool>, prompt: String,
    selection: (count: Int, cancel: () -> Void)? = nil
  ) -> some View {
    modifier(ToolbarSearchModifier(text: text, isPresented: isPresented, prompt: prompt, selection: selection))
  }
}
