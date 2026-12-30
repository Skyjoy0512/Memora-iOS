import Foundation

@main
enum ConversationScrollChecks {
  static func main() {
    typealias View = ConversationScrollState.Viewport
    var state = ConversationScrollState()
    precondition(!state.update(View(offset: 0, height: 700, contentHeight: 400), isUserDriven: false))
    precondition(!state.showsJump)

    // A growing answer never asks for a scroll, whatever its length.
    for height in stride(from: 400.0, through: 4_000, by: 40) {
      precondition(!state.update(View(offset: 0, height: 700, contentHeight: height, bottomInset: 100),
        isUserDriven: false, isAnswering: true))
    }
    precondition(state.showsJump)
    var collapsed = state
    collapsed.collapseJump()
    precondition(!collapsed.showsJump)

    // The arrow brings the person to the end; it returns when the answer grows on.
    // The clearance inset is part of the content, so the bottom offset is
    // contentHeight - height - bottomInset.
    precondition(!state.update(View(offset: 3_200, height: 700, contentHeight: 4_000, bottomInset: 100),
      isUserDriven: false, isAnswering: true))
    precondition(!state.showsJump)
    // At the true bottom with the clearance still counted, no arrow is offered.
    precondition(!state.update(View(offset: 3_400, height: 700, contentHeight: 4_200, bottomInset: 100),
      isUserDriven: false, isAnswering: true))
    precondition(!state.showsJump)
    precondition(!state.update(View(offset: 3_200, height: 700, contentHeight: 4_200, bottomInset: 100),
      isUserDriven: false, isAnswering: true))
    precondition(state.showsJump)

    // The keyboard may only clear the last line for someone reading that line.
    var keyboard = ConversationScrollState()
    _ = keyboard.update(View(offset: 300, height: 700, contentHeight: 1_000), isUserDriven: false)
    precondition(keyboard.update(View(offset: 300, height: 400, contentHeight: 1_000), isUserDriven: false))
    var reading = ConversationScrollState()
    _ = reading.update(View(offset: 0, height: 700, contentHeight: 1_000), isUserDriven: false)
    precondition(!reading.update(View(offset: 0, height: 400, contentHeight: 1_000), isUserDriven: false))
    var dragging = ConversationScrollState()
    _ = dragging.update(View(offset: 300, height: 700, contentHeight: 1_000), isUserDriven: true)
    precondition(!dragging.update(View(offset: 300, height: 400, contentHeight: 1_000), isUserDriven: true))
    var answering = ConversationScrollState()
    _ = answering.update(View(offset: 300, height: 700, contentHeight: 1_000), isUserDriven: false, isAnswering: true)
    precondition(!answering.update(View(offset: 300, height: 400, contentHeight: 1_000), isUserDriven: false, isAnswering: true))

    let before = state
    precondition(!state.update(View(offset: .nan, height: 300, contentHeight: 1_200), isUserDriven: false))
    precondition(state == before)
    print("ConversationScrollChecks: passed (no automatic scrolling, arrow visibility, keyboard, invalid geometry)")
  }
}
