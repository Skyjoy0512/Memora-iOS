"""Guard entry rendering without forbidding purposeful native transitions."""
from pathlib import Path

app = Path(__file__).resolve().parents[2] / "App"


def read_app(name):
    path = app / name
    value = path.read_text()
    if "+" not in path.stem:
        for extra in sorted(app.glob(path.stem + "+*.swift")):
            value += "\n" + extra.read_text()
    return value
motion = (app / "MemoraMotion.swift").read_text()
assert "accessibilityReduceMotion" in motion
assert "repeatForever" not in motion
assert "guard revealProgress < 1 else { return }" in motion
# Requested screen entrances are brief and do not animate every list row.
for name in ("MeetingRow.swift", "ProjectSourceRow.swift"):
    row = (app / name).read_text()
    assert ".memoraAppear(" not in row
    assert ".memoraTextReveal(" not in row
detail = read_app("MeetingDetailView.swift")
assert ".id(selectedSection)" not in detail
assert "sectionTransition" not in detail
root = (app / "RootTabView.swift").read_text()
assert 'Tab(value: tab)' in root
assert 'RootTabBar(' in root and 'selection: $model.selectedTab' in root
assert 'RootTabGlassOverlay(' in root
assert 'toolbar(.hidden, for: .tabBar)' in root
assert 'onCloseAnimationCompleted: completeSidebarAction' in root
assert 'model.composerDismissRequests += 1' in root
capture = (app / "CaptureFloatingButtons.swift").read_text()
assert 'CaptureMenuPopover' in capture
assert 'confirmationDialog' in capture
for obsolete in ('matchedTransitionSource', 'navigationTransition', 'Task.sleep', '.popover('):
    assert obsolete not in capture
assert 'if isVisible {' in capture
assert '.animation(nil, value: isVisible)' in capture
assert 'memoraGlassID' not in capture
assert 'materialize' not in capture
assert 'RootTabCollapseChrome(state: rootTabScroll, role: .tabs, travel: tabBarTravel)' in root
assert 'RootTabCollapseChrome(state: rootTabScroll, role: .composer, travel: tabBarTravel)' in root
assert 'RootTabCollapseChrome(state: rootTabScroll, role: .capture,' in root
assert 'collapseProgress' not in root
assert 'tabBarSlotPlaceholder' not in root
assert 'var collapseState: RootTabScrollState?' in (app / "QuickAIComposer.swift").read_text()
assert 'collapseState: rootTabScroll' in (app / "RootTabView.swift").read_text()
assert "navigationTransition" in read_app("LibraryView.swift")
assert "memoraZoomSource" in read_app("LibraryView.swift")
assert "matchedTransitionSource" in (app / "MatchedTransitionSourceIfAvailable.swift").read_text()

# Shared motion tokens and one-shot entrance rules.
for token in ("enum Duration", "static let tabFade", "static let entrance",
              "static let reading", "static let emptyState", "static let completion"):
    assert token in motion, token
tab_block = motion[motion.index("private struct MemoraTabContentFade"):motion.index("private struct MemoraReadingAppear")]
assert ".offset(" not in tab_block and ".scaleEffect(" not in tab_block
assert ".opacity(" in tab_block and "accessibilityReduceMotion" in tab_block
assert "withTransaction(Transaction(animation: nil))" in tab_block
for name in ("HomeView.swift", "LibraryView.swift", "SearchView.swift"):
    source = read_app(name)
    assert ".memoraTabContent(isSelected:" in source, name
    assert ".memoraAppear(" not in source, name
for name in ("MeetingDetailView.swift", "DocumentDetailView.swift", "ProjectSourceDetailView.swift"):
    assert ".memoraReadingAppear()" in read_app(name), name
content = (app / "ContentView.swift").read_text()
assert "isRootRevealed" not in content and "revealRootContent" not in content
assert "MemoraLaunchView" not in content and "MemoraSplashView" not in content
assert ".accessibilityHidden(model.isImporting || appLock.isLocked || appLock.isCovered)" in content
search = (app / "SearchView.swift").read_text()
assert "model.isAIChatResponding ? 0 : 1" not in search
assert ".tracksRootTabScroll()" in read_app("HomeView.swift")
assert ".tracksRootTabScroll()" in read_app("LibraryView.swift")
assert ".tracksRootTabScroll()" in search
for removed in ("MemoraLaunchView.swift", "MemoraSplashView.swift", "MemoraSplashTimeline.swift"):
    assert not (app / removed).exists(), removed
for block_name in ("MemoraReadingAppear", "MemoraEmptyStateAppear"):
    block = motion[motion.index("private struct " + block_name):]
    block = block[:block.index("\n}\n", block.index("func body"))]
    assert ".opacity(" in block and "accessibilityReduceMotion" in block, block_name
    assert ".offset(" not in block and ".scaleEffect(" not in block, block_name
completion_block = motion[motion.index("private struct MemoraCompletionReveal"):]
completion_block = completion_block[:completion_block.index("private struct MemoraTextReveal")]
assert "reduceMotion ? 0 : 4" in completion_block
assert "revealTask?.cancel()" in completion_block
assert "revealGeneration == generation" in completion_block
assert "if revealTask == nil { isVisible = true }" in completion_block
assert "isVisible = true" in completion_block[completion_block.index(".onDisappear"):]
assert ".memoraCompletionReveal(revision: meeting.activeSummaryVersionID)" in detail
followups = (app / "AIFollowUpList.swift").read_text()
assert "Double(index)" not in followups
assert followups.count(".animation(reduceMotion ? nil :") == 1

# Every animation that changes layout or journeys across a screen must be
# gated by Reduce Motion. Shared press feedback is brief and the continuous
# renderers pause themselves through their own `reduceMotion` checks.
# Only these two styles share the press-feedback exemption; every other style,
# including MemoraQuietButtonStyle.swift, must gate its own animation.
press_styles = {"MemoraButtonStyle.swift", "MemoraMenuButtonStyle.swift"}
assert "MemoraQuietButtonStyle.swift" not in press_styles

def animation_nil_first_argument(line):
    marker = ".animation("
    start = 0
    found = False
    while True:
        start = line.find(marker, start)
        if start == -1:
            return found
        found = True
        argument = line[start + len(marker):].lstrip()
        if not argument.startswith("nil"):
            return False
        rest = argument[len("nil"):].lstrip()
        if not (rest.startswith(",") or rest.startswith(")")):
            return False
        start += len(marker)

findings = []
for path in sorted(app.glob("*.swift")):
    if path.name == "MemoraMotion.swift":
        continue
    lines = path.read_text().splitlines()
    for index, line in enumerate(lines):
        if "withAnimation(" in line:
            window = "\n".join(lines[max(0, index - 8): index + 1])
            if "reduceMotion" not in window:
                findings.append(f"{path.name}:{index + 1} withAnimation without Reduce Motion")
        if ".animation(" in line and "TimelineView(.animation" not in line and path.name not in press_styles:
            if "reduceMotion" not in line and not animation_nil_first_argument(line):
                findings.append(f"{path.name}:{index + 1} .animation without Reduce Motion")
assert not findings, findings
assert "repeatForever" not in "".join(path.read_text() for path in app.glob("*.swift"))

print("Motion policy passed: bounded entries, native capture menus, bottom icon tabs, journal Hero, and Reduce Motion")
