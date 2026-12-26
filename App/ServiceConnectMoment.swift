import SwiftUI

/// The one-shot reaction when a service actually finishes connecting: the plug
/// slides into the service mark, the mark hops, three sparks clear, and the
/// confirmation appears after 0.3 seconds. Reduce Motion shows the finished
/// state without moving anything.
struct ServiceConnectMoment: View {
  var serviceID: String
  var serviceName: String
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var plugInserted = false
  @State private var partnerHop = 0
  @State private var sparksVisible = false
  @State private var sparksGrow = false
  @State private var labelVisible = false

  var body: some View {
    VStack(spacing: MemoraSpacing.md) {
      ZStack {
        AIPluginIconView(icon: .resolve(pluginID: "service:" + serviceID, name: serviceName), size: 24)
          .frame(width: 52, height: 52)
          .background(MemoraPalette.selection,
                      in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
          .offset(x: 36, y: partnerHop == 1 ? -7 : 0)
          .animation(reduceMotion ? nil : .spring(duration: 0.2, bounce: 0.55), value: partnerHop)

        ForEach(0..<3, id: \.self) { index in
          Capsule()
            .fill(MemoraPalette.textPrimary)
            .frame(width: 12, height: 2)
            .rotationEffect(.degrees(Double(index - 1) * 38))
            .scaleEffect(sparksGrow ? 1.1 : 0.5)
            .offset(x: 17 + (sparksGrow ? 9 : 0),
                    y: CGFloat(index - 1) * (sparksGrow ? 10 : 3))
            .opacity(sparksVisible ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.38), value: sparksGrow)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: sparksVisible)
        }

        Image(icon: .plugsConnected, size: 24)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 46, height: 46)
          .background(MemoraPalette.card, in: Circle())
          .offset(x: plugInserted ? 2 : -72)
          .animation(reduceMotion ? nil : .easeIn(duration: 0.32), value: plugInserted)
      }
      .frame(width: 210, height: 70)

      Text("つながりました")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .opacity(labelVisible ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: labelVisible)
        .accessibilityHidden(!labelVisible)
    }
    .padding(.horizontal, MemoraSpacing.xl)
    .padding(.vertical, MemoraSpacing.lg)
    .background(MemoraPalette.card,
                in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("つながりました")
    .task { await runMoment() }
  }

  private func runMoment() async {
    if reduceMotion {
      plugInserted = true
      partnerHop = 0
      sparksVisible = false
      sparksGrow = true
      labelVisible = true
      return
    }
    plugInserted = true
    try? await Task.sleep(for: .milliseconds(300))
    guard !Task.isCancelled else { return }
    partnerHop = 1
    sparksVisible = true
    sparksGrow = true
    labelVisible = true
    try? await Task.sleep(for: .milliseconds(150))
    guard !Task.isCancelled else { return }
    partnerHop = 0
    try? await Task.sleep(for: .milliseconds(120))
    guard !Task.isCancelled else { return }
    sparksVisible = false
  }
}

extension View {
  /// Shows the connection moment once when the binding turns true and clears
  /// it again after the short confirmation has been seen.
  func serviceConnectMoment(isPresented: Binding<Bool>, serviceID: String, serviceName: String) -> some View {
    modifier(ServiceConnectMomentModifier(isPresented: isPresented,
                                          serviceID: serviceID, serviceName: serviceName))
  }
}

private struct ServiceConnectMomentModifier: ViewModifier {
  @Binding var isPresented: Bool
  var serviceID: String
  var serviceName: String
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hideTask: Task<Void, Never>?

  func body(content: Content) -> some View {
    content
      .overlay {
        if isPresented {
          ServiceConnectMoment(serviceID: serviceID, serviceName: serviceName)
            .transition(.opacity)
            .allowsHitTesting(false)
        }
      }
      .onChange(of: isPresented) { _, shown in
        guard shown else {
          hideTask?.cancel()
          hideTask = nil
          return
        }
        InteractionFeedback.shared.send(.success)
        hideTask?.cancel()
        hideTask = Task { @MainActor in
          try? await Task.sleep(for: .seconds(2.2))
          guard !Task.isCancelled else { return }
          withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            isPresented = false
          }
        }
      }
      .onDisappear {
        hideTask?.cancel()
        hideTask = nil
      }
  }
}
