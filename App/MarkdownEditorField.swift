import SwiftUI
import UIKit

struct MarkdownEditorField: View {
  @Binding var markdown: String
  var font: Font
  var minHeight: CGFloat
  var isFocused: FocusState<Bool>.Binding? = nil
  var onStructure: ((MarkdownEditingAction) -> Void)?
  var allowsStructure = true
  var bindsSwiftUIFocus = true
  /// A plain binding for editors that focus the UIKit text view themselves
  /// instead of through a SwiftUI focus modifier.
  var manualFocus: Binding<Bool>? = nil

  private var focusBinding: Binding<Bool> {
    if let manualFocus { return manualFocus }
    if let isFocused {
      return Binding(get: { isFocused.wrappedValue }, set: { isFocused.wrappedValue = $0 })
    }
    return .constant(false)
  }

  var body: some View {
    Group {
      if bindsSwiftUIFocus, let isFocused {
        MarkdownTextSurface(markdown: $markdown, isFocused: focusBinding,
          onStructure: onStructure, allowsStructure: allowsStructure, textStyle: textStyle,
          minimumHeight: minHeight, bindsSwiftUIFocus: true)
          .focused(isFocused)
      } else {
        MarkdownTextSurface(markdown: $markdown, isFocused: focusBinding,
          onStructure: onStructure, allowsStructure: allowsStructure, textStyle: textStyle,
          minimumHeight: minHeight, bindsSwiftUIFocus: false)
      }
    }
      .frame(minHeight: minHeight)
      .contentShape(Rectangle())
      // A tap anywhere in the editor focuses it even when the tap lands on the
      // wrapper rather than the text view's own glyph run. The simultaneous
      // gesture keeps UITextView's caret placement and selection intact.
      .simultaneousGesture(TapGesture().onEnded {
        if !focusBinding.wrappedValue { focusBinding.wrappedValue = true }
      })
  }

  private var textStyle: UIFont.TextStyle {
    if font == .title || font == .title.bold() { return .title1 }
    if font == .title2 || font == .title2.bold() || font == MemoraTypography.heading(1) { return .title2 }
    if font == .title3 || font == .title3.bold() || font == MemoraTypography.heading(2) { return .title3 }
    if font == .headline { return .headline }
    if font == MemoraTypography.body.weight(.semibold) { return .headline }
    if font == .subheadline { return .subheadline }
    return .body
  }
}

private func anotherTextInputIsFocused(in root: UIView, than editor: UIView) -> Bool {
  if root !== editor, (root is UITextField || root is UITextView), root.isFirstResponder { return true }
  return root.subviews.contains { anotherTextInputIsFocused(in: $0, than: editor) }
}

private struct MarkdownTextSurface: UIViewRepresentable {
  @Binding var markdown: String
  var isFocused: Binding<Bool>
  var onStructure: ((MarkdownEditingAction) -> Void)?
  var allowsStructure = true
  var textStyle: UIFont.TextStyle
  var minimumHeight: CGFloat
  var bindsSwiftUIFocus: Bool

  func makeCoordinator() -> Coordinator { Coordinator(self) }

  func makeUIView(context: Context) -> UITextView {
    let view = UITextView()
    view.backgroundColor = .clear
    view.isScrollEnabled = false
    view.adjustsFontForContentSizeCategory = true
    view.textContainerInset = .zero
    view.textContainer.lineFragmentPadding = 0
    view.delegate = context.coordinator
    view.accessibilityLabel = "本文"
    context.coordinator.installToolbar(on: view)
    context.coordinator.observeKeyboard()
    return view
  }

  func updateUIView(_ view: UITextView, context: Context) {
    context.coordinator.parent = self
    let category = view.traitCollection.preferredContentSizeCategory
    if (context.coordinator.lastMarkdown != markdown || context.coordinator.category != category), view.markedTextRange == nil {
      context.coordinator.isApplyingExternalUpdate = true
      defer { context.coordinator.isApplyingExternalUpdate = false }
      let selection = view.selectedRange
      view.attributedText = MarkdownEditingText.attributed(markdown, textStyle: textStyle)
      let location = min(selection.location, view.attributedText.length)
      view.selectedRange = NSRange(location: location, length: min(selection.length, view.attributedText.length - location))
      context.coordinator.lastMarkdown = markdown
      context.coordinator.category = category
      view.typingAttributes = MarkdownEditingText.typingAttributes(textStyle: textStyle)
    }
    if isFocused.wrappedValue, !view.isFirstResponder {
      DispatchQueue.main.async {
        guard context.coordinator.parent.isFocused.wrappedValue, let window = view.window else { return }
        guard !anotherTextInputIsFocused(in: window, than: view) else { return }
        view.becomeFirstResponder()
      }
    } else if bindsSwiftUIFocus, !isFocused.wrappedValue, view.isFirstResponder {
      view.resignFirstResponder()
    }
  }

  func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
    guard let width = proposal.width else { return nil }
    // An empty text view otherwise has no height, leaving the visible editor
    // area inert and untappable. The view itself must cover the same height.
    let measured = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
    return CGSize(width: width, height: max(minimumHeight, measured))
  }

  final class Coordinator: NSObject, UITextViewDelegate {
    var parent: MarkdownTextSurface
    var lastMarkdown: String?
    var category: UIContentSizeCategory?
    var isApplyingExternalUpdate = false
    var wasComposing = false
    weak var textView: UITextView?

    init(_ parent: MarkdownTextSurface) { self.parent = parent }

    func textViewDidBeginEditing(_ textView: UITextView) {
      parent.isFocused.wrappedValue = true
      DispatchQueue.main.async { [weak self] in self?.revealCaret() }
    }
    func textViewDidEndEditing(_ textView: UITextView) {
      publishCommittedText(textView)
      parent.isFocused.wrappedValue = false
    }
    func textViewDidChange(_ textView: UITextView) {
      // Marked text belongs to UIKit until conversion commits. Publishing it
      // could make SwiftUI replace the editor or interpret Return as a new block.
      guard textView.markedTextRange == nil else { wasComposing = true; return }
      wasComposing = false
      publishCommittedText(textView)
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
      // Some input methods unmark during a selection change without another
      // text-change callback. Flush that committed value exactly once as well.
      guard textView.isFirstResponder else { return }
      guard textView.markedTextRange == nil else { wasComposing = true; return }
      guard wasComposing else { return }
      wasComposing = false
      publishCommittedText(textView)
    }

    private func publishCommittedText(_ textView: UITextView) {
      guard !isApplyingExternalUpdate, textView.markedTextRange == nil else { return }
      let value = MarkdownEditingText.markdown(textView.attributedText)
      guard lastMarkdown != value else { return }
      lastMarkdown = value
      parent.markdown = value
      textView.invalidateIntrinsicContentSize()
    }

    func observeKeyboard() {
      NotificationCenter.default.addObserver(self, selector: #selector(revealCaret),
        name: UIResponder.keyboardDidShowNotification, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func revealCaret() {
      guard let textView, textView.isFirstResponder, let selection = textView.selectedTextRange else { return }
      var ancestor = textView.superview
      while let view = ancestor {
        // A horizontal table consumes ScrollViewReader's target lookup. Move
        // the actual vertical ancestor so the selected cell clears the keyboard.
        if let scroll = view as? UIScrollView, scroll.isScrollEnabled,
           scroll.contentSize.height > scroll.bounds.height - scroll.adjustedContentInset.top - scroll.adjustedContentInset.bottom + 1 {
          let caret = textView.caretRect(for: selection.end)
          let target = textView.convert(caret, to: scroll).insetBy(dx: 0, dy: -16)
          scroll.scrollRectToVisible(target, animated: !UIAccessibility.isReduceMotionEnabled)
          return
        }
        ancestor = view.superview
      }
    }

    func installToolbar(on view: UITextView) {
      textView = view
      let bold = button("太字", icon: .bold) { self.toggle(.traitBold) }
      let italic = button("斜体", icon: .italic) { self.toggle(.traitItalic) }
      let done = button("完了", title: "完了") { self.finish() }
      done.tintColor = .systemBlue
      if parent.allowsStructure {
        let formatting = [
          button("本文", icon: .textAlignleft) { self.structure(.paragraph) },
          button("見出し", icon: .heading) { self.structure(.heading) },
          bold, italic,
          button("箇条書き", icon: .listBulletRectangle) { self.structure(.bullet) },
          button("番号付き", icon: .listOrdered) { self.structure(.numbered) },
          button("チェックリスト", icon: .checklist) { self.structure(.checklist) }
        ]
        let table = [
          button("チェック状態を切り替える", icon: .checkmark) { self.structure(.toggleCheck) },
          button("表を挿入", icon: .tablecells) { self.structure(.table) },
          button("行を追加", title: "行＋") { self.structure(.addRow) },
          button("列を追加", title: "列＋") { self.structure(.addColumn) },
          button("この行を削除", title: "行−") { self.structure(.deleteRow) },
          button(parent.onStructure == nil ? "最後の列を削除" : "この列を削除", title: "列−") { self.structure(.deleteColumn) }
        ]
        view.inputAccessoryView = MarkdownEditingToolbar(buttons: formatting + table, done: done)
      } else {
        view.inputAccessoryView = MarkdownEditingToolbar(buttons: [bold, italic], done: done)
      }
    }

    private func button(_ label: String, icon: MemoraIcon? = nil, title: String? = nil,
      handler: @escaping () -> Void) -> UIButton {
      var configuration = UIButton.Configuration.plain()
      configuration.title = title
      let iconSize = min(UIFontMetrics(forTextStyle: .body).scaledValue(for: 18), 24)
      configuration.image = icon.flatMap { UIImage(icon: $0, size: iconSize)?.withRenderingMode(.alwaysTemplate) }
      configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
        var attributes = attributes
        attributes.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
          for: UIFont.systemFont(ofSize: 15, weight: .medium), maximumPointSize: 20)
        return attributes
      }
      configuration.contentInsets = .zero
      let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in handler() })
      button.accessibilityLabel = label
      button.tintColor = .label
      return button
    }

    @objc private func finish() {
      guard let textView else { return }
      // Resigning lets the input method commit its current conversion first.
      textView.resignFirstResponder()
      publishCommittedText(textView)
      parent.isFocused.wrappedValue = false
    }

    private func toggle(_ trait: UIFontDescriptor.SymbolicTraits) {
      guard let textView, textView.markedTextRange == nil else { return }
      let range = textView.selectedRange
      if range.length == 0 {
        var attributes = textView.typingAttributes
        attributes[.font] = toggled(attributes[.font] as? UIFont, trait: trait)
        textView.typingAttributes = attributes
      } else {
        let value = NSMutableAttributedString(attributedString: textView.attributedText)
        value.enumerateAttribute(.font, in: range) { font, segment, _ in
          value.addAttribute(.font, value: self.toggled(font as? UIFont, trait: trait), range: segment)
        }
        textView.attributedText = value
        textView.selectedRange = range
        textViewDidChange(textView)
      }
    }

    private func toggled(_ font: UIFont?, trait: UIFontDescriptor.SymbolicTraits) -> UIFont {
      let font = font ?? .preferredFont(forTextStyle: parent.textStyle)
      var traits = font.fontDescriptor.symbolicTraits
      if traits.contains(trait) { traits.remove(trait) } else { traits.insert(trait) }
      return UIFont(descriptor: font.fontDescriptor.withSymbolicTraits(traits) ?? font.fontDescriptor, size: font.pointSize)
    }

    private func structure(_ action: MarkdownEditingAction) {
      guard parent.allowsStructure, let textView, textView.markedTextRange == nil else { return }
      textViewDidChange(textView)
      if let handler = parent.onStructure {
        handler(action)
      } else {
        let prefix = (textView.text as NSString).substring(to: min(textView.selectedRange.location, (textView.text as NSString).length))
        let line = prefix.components(separatedBy: "\n").count - 1
        let lines = parent.markdown.components(separatedBy: "\n")
        let location = lines.prefix(line).reduce(0) { $0 + ($1 as NSString).length + 1 }
        let value = MarkdownEditingAction.applying(action, to: parent.markdown,
          selection: NSRange(location: location, length: 0))
        parent.markdown = value
      }
    }
  }
}
