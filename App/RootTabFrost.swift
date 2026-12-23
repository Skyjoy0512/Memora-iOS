import SwiftUI
import UIKit

/// A soft frost that reaches from just above the icon row to the bottom edge.
/// The UIKit blur and its gradient mask are used instead of a SwiftUI material
/// so the layer composites reliably above the TabView's hosted content.
struct RootTabFrost: UIViewRepresentable {
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

  func makeUIView(context: Context) -> RootTabFrostView {
    let view = RootTabFrostView()
    view.reduceTransparency = reduceTransparency
    return view
  }

  func updateUIView(_ uiView: RootTabFrostView, context: Context) {
    uiView.reduceTransparency = reduceTransparency
  }
}

final class RootTabFrostView: UIView {
  private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
  private let tintView = UIView()
  private let blurMask = CAGradientLayer()
  private let tintGradient = CAGradientLayer()

  var reduceTransparency = false {
    didSet {
      if oldValue != reduceTransparency { updateStyle() }
    }
  }

  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = false
    isAccessibilityElement = false
    clipsToBounds = true

    blurView.isUserInteractionEnabled = false
    tintView.isUserInteractionEnabled = false
    addSubview(blurView)
    addSubview(tintView)

    blurMask.startPoint = CGPoint(x: 0.5, y: 0)
    blurMask.endPoint = CGPoint(x: 0.5, y: 1)
    blurView.layer.mask = blurMask

    tintGradient.startPoint = CGPoint(x: 0.5, y: 0)
    tintGradient.endPoint = CGPoint(x: 0.5, y: 1)
    tintView.layer.addSublayer(tintGradient)

    registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: RootTabFrostView, _) in
      view.updateStyle()
    }
    updateStyle()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override var intrinsicContentSize: CGSize {
    CGSize(width: UIView.noIntrinsicMetric, height: 140)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    blurView.frame = bounds
    tintView.frame = bounds
    blurMask.frame = blurView.bounds
    tintGradient.frame = tintView.bounds
  }

  private func updateStyle() {
    let background = UIColor(MemoraPalette.background)
      .resolvedColor(with: traitCollection)

    if reduceTransparency {
      tintGradient.colors = [background.cgColor, background.cgColor]
      tintGradient.locations = [0, 1]
      blurView.isHidden = true
      return
    }

    tintGradient.colors = [
      background.withAlphaComponent(0).cgColor,
      background.withAlphaComponent(0.65).cgColor,
      background.withAlphaComponent(0.95).cgColor,
      background.withAlphaComponent(1).cgColor,
    ]
    tintGradient.locations = [0, 0.15, 0.32, 0.45]

    blurMask.colors = [
      UIColor.clear.cgColor,
      UIColor.black.withAlphaComponent(0.65).cgColor,
      UIColor.black.withAlphaComponent(0.95).cgColor,
      UIColor.black.cgColor,
    ]
    blurMask.locations = [0, 0.16, 0.36, 0.5]
    blurView.isHidden = false
  }
}
