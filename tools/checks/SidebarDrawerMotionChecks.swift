import CoreGraphics
import Foundation

@main
struct SidebarDrawerMotionChecks {
  static func main() {
    let width: CGFloat = 320
    precondition(SidebarDrawerMotion.axis(translation: CGSize(width: 4, height: 3), locked: nil) == .undecided)
    precondition(SidebarDrawerMotion.axis(translation: CGSize(width: 12, height: 10), locked: nil) == .horizontal)
    precondition(SidebarDrawerMotion.axis(translation: CGSize(width: 10, height: 14), locked: nil) == .vertical)
    precondition(SidebarDrawerMotion.axis(translation: CGSize(width: 12, height: 90), locked: .horizontal) == .horizontal)
    precondition(SidebarDrawerMotion.axis(translation: CGSize(width: 90, height: 12), locked: .vertical) == .vertical)

    precondition(SidebarDrawerMotion.offset(isOpen: false, translation: 100, width: width) == 100)
    precondition(SidebarDrawerMotion.offset(isOpen: false, translation: 500, width: width) == width)
    precondition(SidebarDrawerMotion.offset(isOpen: true, translation: -100, width: width) == 220)
    precondition(SidebarDrawerMotion.offset(isOpen: true, translation: -500, width: width) == 0)
    precondition(SidebarDrawerMotion.offset(isOpen: true, translation: 40, width: width) == width)

    // Opening: distance or flick velocity can commit, while a reversing swipe cancels.
    precondition(SidebarDrawerMotion.shouldOpen(wasOpen: false, translation: 115, predictedTranslation: 130, width: width))
    precondition(!SidebarDrawerMotion.shouldOpen(wasOpen: false, translation: 90, predictedTranslation: 120, width: width))
    precondition(SidebarDrawerMotion.shouldOpen(wasOpen: false, translation: 60, predictedTranslation: 180, width: width))
    precondition(!SidebarDrawerMotion.shouldOpen(wasOpen: false, translation: 70, predictedTranslation: 20, width: width))

    // Closing: a short flick closes; a reversal keeps it open.
    precondition(!SidebarDrawerMotion.shouldOpen(wasOpen: true, translation: -20, predictedTranslation: -190, width: width))
    precondition(!SidebarDrawerMotion.shouldOpen(wasOpen: true, translation: -130, predictedTranslation: -140, width: width))
    precondition(SidebarDrawerMotion.shouldOpen(wasOpen: true, translation: -40, predictedTranslation: -30, width: width))
    precondition(SidebarDrawerMotion.shouldOpen(wasOpen: true, translation: -90, predictedTranslation: 30, width: width))

    precondition(SidebarDrawerMotion.springVelocity(for: 800, width: width) == 2.5)
    precondition(SidebarDrawerMotion.springVelocity(for: 9_000, width: width) == 4)
    precondition(SidebarDrawerMotion.springVelocity(for: .nan, width: width) == 0)
    precondition(SidebarDrawerMotion.springVelocity(for: 800, width: 0) == 0)

    print("SidebarDrawerMotionChecks: passed (axis lock, clamping, distance/projection settle, reversal, velocity normalization)")
  }
}
