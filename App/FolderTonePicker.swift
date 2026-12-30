import SwiftUI

/// The seven folder colours in one row. The name of a colour is read out, so
/// choosing never depends on seeing it.
struct FolderTonePicker: View {
  @Binding var selection: MemoraTone
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var centers: [String: CGPoint] = [:]
  @State private var pickerSize: CGSize = .zero
  @State private var rippleTone: MemoraTone?
  @State private var rippleOrigin: CGPoint = .zero
  @State private var rippleScale: CGFloat = 0.2
  @State private var rippleOpacity: Double = 0
  @State private var rippleTask: Task<Void, Never>?

  var body: some View {
    let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: typeSize.isAccessibilitySize ? 4 : 7)
    LazyVGrid(columns: columns, spacing: MemoraSpacing.sm) {
      ForEach(MemoraTone.folderCases) { tone in
        let isSelected = selection == tone
        Button {
          guard !isSelected else { return }
          InteractionFeedback.shared.send(.selection)
          withAnimation(reduceMotion ? nil : .interpolatingSpring(stiffness: 260, damping: 20)) {
            selection = tone
          }
          guard !reduceMotion, let origin = centers[tone.rawValue] else { return }
          rippleTask?.cancel()
          rippleTone = tone
          rippleOrigin = origin
          rippleScale = 0.2
          rippleOpacity = 0.5
          let extent = max(pickerSize.width, pickerSize.height) / 36 + 2
          withAnimation(.timingCurve(0.35, 0.6, 0.2, 1, duration: 0.62)) { rippleScale = extent }
          rippleTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(480))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { rippleOpacity = 0 }
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled else { return }
            rippleTone = nil
          }
        } label: {
          MemoraToneFill(tone: tone)
            .frame(width: 32, height: 32)
            .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.swatch, style: .continuous))
            .padding(MemoraSpacing.xs)
            .overlay {
              if isSelected {
                RoundedRectangle(cornerRadius: MemoraRadius.swatchRing, style: .continuous)
                  .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2)
              }
            }
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
            .onGeometryChange(for: CGPoint.self) { proxy in
              let frame = proxy.frame(in: .named("folderTonePicker"))
              return CGPoint(x: frame.midX, y: frame.midY)
            } action: { center in
              centers[tone.rawValue] = center
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("色 \(tone.name)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("folder.tone.\(tone.rawValue)")
      }
    }
    .coordinateSpace(name: "folderTonePicker")
    .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
      pickerSize = size
    }
    .overlay {
      if let rippleTone {
        MemoraToneFill(tone: rippleTone)
          .frame(width: 36, height: 36)
          .clipShape(Circle())
          .scaleEffect(rippleScale)
          .position(rippleOrigin)
          .opacity(rippleOpacity)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
    }
    .onDisappear { rippleTask?.cancel() }
  }
}

/// How the folder will look in the Library, while its name, colour and symbol
/// are being chosen.
struct FolderLookPreview: View {
  var name: String
  var symbol: FolderIcon
  var tone: MemoraTone

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text(name.isEmpty ? "フォルダ名" : name)
        .memoraCalmTitle(28)
        .lineLimit(2)
        .minimumScaleFactor(0.7)
        .opacity(name.isEmpty ? 0.45 : 1)
      Spacer(minLength: MemoraSpacing.md)
      MemoraFolderMotionGlyph(symbol: symbol.rawValue, size: 56, arrivalDelay: 0.05, replayKey: tone.rawValue)
    }
    .padding(MemoraSpacing.xl)
    .frame(maxWidth: .infinity, minHeight: 176, alignment: .topLeading)
    .memoraTone(tone)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("見本、\(name.isEmpty ? "フォルダ名" : name)、色 \(tone.name)、\(symbol.accessibilityName)")
  }
}
