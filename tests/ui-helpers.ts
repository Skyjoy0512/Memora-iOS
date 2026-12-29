import { expect } from 'e2e';
import { existsSync } from 'node:fs';
import { appDataContainer, recordingDraftFileIn } from './sqlite-fixture-helpers';

// Native actions wait for the destination to finish moving before touching it.
export async function tapControl(screenOrLocator: any, locator: any = screenOrLocator) {
  await expect(locator).toBeVisible();
  await stableBounds(locator);
  await locator.tap();
}

// agent-device's fill clears by tapping the middle-right of a multiline field
// and sending at most 120 backspaces. That is not Select All and leaves text
// after the caret. Exercise UIKit's actual selection/paste actions instead.
export async function replaceEditorWithPaste(screen: any, device: any, editor: any, value: string) {
  await device.setClipboard(value);
  for (let attempt = 0; attempt < 3; attempt++) {
    await selectAllEditorText(screen, editor);
    const paste = await nativeEditMenuItem(screen, /^(ペースト|Paste)$/);
    await paste.tap().catch(() => {});
    try {
      await expect(editor).toHaveValue(value, { timeout: 2_500 });
      return;
    } catch { /* The system edit menu can redraw while the paste lands. */ }
  }
  await expect(editor).toHaveValue(value);
}

export async function selectAllEditorText(screen: any, editor: any) {
  await expect(editor).toBeFocused();
  await stableBounds(editor);
  // A multiline field's centre may be empty space after a short last line.
  // Tap actual text, then tap the caret to open UIKit's editing menu.
  await editor.tap({ position: { x: 12, y: 10 } });
  await stableBounds(editor);
  const name = /^(すべてを選択|全選択|Select All)$/;
  const visible = async () => await screen.getByRole('menuitem', { name }).isVisible()
    || await screen.getByRole('listitem', { name }).isVisible();
  if (!(await visible())) await editor.tap({ position: { x: 12, y: 10 } });
  await tapControl(await nativeEditMenuItem(screen, name));
}

async function nativeEditMenuItem(screen: any, name: RegExp) {
  // UIKit exposes both edit-menu presentations: the table cell is a menuitem,
  // while the transcript's system callout contains listitems on the same OS.
  const menu = screen.getByRole('menuitem', { name });
  const callout = screen.getByRole('listitem', { name });
  await expect.poll(async () => await menu.isVisible() || await callout.isVisible()).toBe(true);
  return await menu.isVisible() ? menu : callout;
}

export async function openSummaryImageMenu(screen: any) {
  const image = screen.getByTestId('summary.poster.inline');
  for (let attempt = 0; attempt < 12; attempt++) {
    const box = await image.boundingBox();
    if (box && box.y + box.height / 2 >= 150 && box.y + box.height / 2 <= 650) break;
    const downward = !box || box.y + box.height / 2 > 650;
    await screen.swipe({ from: { x: 215, y: downward ? 650 : 300 }, to: { x: 215, y: downward ? 400 : 550 }, duration: 500 });
  }
  await stableBounds(image);
  await image.longPress({ duration: 800 });
  await expect(screen.getByRole('button', { name: '拡大・共有', exact: true })).toBeVisible();
}

export async function openSummaryPoster(screen: any) {
  await openSummaryImageMenu(screen);
  await tapControl(screen.getByRole('button', { name: '拡大・共有', exact: true }));
}

async function stableBounds(control: any) {
  let box: any;
  let previous = '';
  let stableReads = 0;
  await expect.poll(async () => {
    box = await control.boundingBox();
    if (!box) { stableReads = 0; return false; }
    const signature = [box.x, box.y, box.width, box.height].map(value => value.toFixed(2)).join(',');
    stableReads = signature === previous ? stableReads + 1 : 0;
    previous = signature;
    return stableReads >= 2;
  }).toBe(true);
  return box;
}

export async function tapTab(screen: any, name: string) {
  // The middle tab used to be Projects. Its folder workspace now lives in the
  // Library, so older tests that still ask for Projects land there.
  const destination = name === 'プロジェクト' ? 'ライブラリ' : name;
  const ids: Record<string, string> = { 'ホーム': 'home', 'ライブラリ': 'files', 'ジャーナル': 'journal', 'Ask AI': 'askAI' };
  const id = ids[destination];
  if (id) {
    const tab = screen.getByTestId(`root.tab.${id}`);
    const closeMarketplace = screen.getByTestId('marketplace.close');
    for (let attempt = 0; attempt < 4 && !await tab.isVisible().catch(() => false); attempt++) {
      if (await closeMarketplace.isVisible().catch(() => false)) {
        await closeMarketplace.tap().catch(() => {});
        await new Promise(resolve => setTimeout(resolve, 300));
        break;
      }
      await new Promise(resolve => setTimeout(resolve, 120));
    }
    const back = screen.getByTestId('BackButton').first();
    for (let depth = 0; depth < 4 && !await tab.isVisible().catch(() => false) && await back.isVisible().catch(() => false); depth++) {
      await back.tap().catch(() => {});
      await new Promise(resolve => setTimeout(resolve, 350));
    }
    // Scrolling down collapses the root tab row; scrolling back up reveals it.
    for (let attempt = 0; attempt < 3 && !await tab.isVisible().catch(() => false) && !await back.isVisible().catch(() => false); attempt++) {
      await screen.swipe({ from: { x: 180, y: 300 }, to: { x: 180, y: 660 }, duration: 420 });
    }
    const selected = screen.getByRole('button', { name: destination, exact: true, selected: true });
    if (!await selected.isVisible().catch(() => false)) await tapControl(tab);
    await expect(tab).toBeSelected();
    return;
  }
  await tapControl(screen, screen.getByLabel('メニュー').first());
  const auxiliary = destination === 'ツール' ? 'マーケットプレイス' : destination;
  await tapControl(screen, screen.getByRole('button', { name: auxiliary, exact: true }));
}

// The Library's old segmented control is gone; folders are the Library itself.
export async function selectLibrarySection(screen: any, name: string) {
  if (name === 'プロジェクト') { await tapTab(screen, 'プロジェクト'); return; }
  if (name === 'ファイル' || name === 'ライブラリ') { await tapTab(screen, 'ライブラリ'); return; }
  throw new Error(`Unknown library section: ${name}`);
}

export async function selectFolderSection(screen: any, name: '概要' | 'ファイル' | 'チャット' | '成果物') {
  // A pushed folder can leave the previous screen's matching control in the
  // accessibility tree; the top screen's tab is the last one.
  const tab = screen.getByRole('button', { name, exact: true }).last();
  await tapControl(tab);
  await expect(tab).toBeSelected();
}

export async function openFolderAddMenu(screen: any) {
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: '追加', exact: true }));
}

export async function openNewNoteFromCapture(screen: any) {
  await tapControl(screen.getByRole('button', { name: '追加メニュー', exact: true }));
  await tapControl(screen.getByRole('button', { name: /^ノートと資料を追加(、|$)/ }));
}

// Finishes a page editor after typing. The Markdown accessory toolbar's 完了
// can dismiss the keyboard first, so keep tapping the save/完了 control until
// the editor sheet has actually closed.
export async function finishDocumentEditor(screen: any) {
  const editorTitle = screen.getByText('文書を編集', { exact: true });
  for (let attempt = 0; attempt < 10; attempt++) {
    if (!(await editorTitle.isVisible().catch(() => false))) break;
    const keyboardOpen = await screen.getByRole('keyboard').isVisible().catch(() => false);
    const save = screen.getByRole('button', { name: '保存', exact: true });
    const done = screen.getByRole('button', { name: '完了', exact: true }).first();
    if (await save.isVisible().catch(() => false)) {
      await tapControl(save);
    } else if (keyboardOpen) {
      await tapControl(done);
      await expect.poll(async () => await screen.getByRole('keyboard').isVisible().catch(() => false)).toBe(false);
    } else {
      await tapControl(done);
    }
    await new Promise(resolve => setTimeout(resolve, 350));
  }
  await expect(editorTitle).not.toBeVisible({ timeout: 10_000 });
}

// Creates a page from the Library's options menu, then files it into the named
// folder through the real search and folder-picker path. The caller is at the
// Library root before and after this helper.
export async function createPageAndFileInFolder(screen: any, folderName: string, title: string, body: string) {
  const escaped = (value: string) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいページ', exact: true }));
  await expect(screen.getByText('文書を編集', { exact: true })).toBeVisible();
  const titleField = screen.getByPlaceholder('タイトル');
  await tapControl(screen, titleField).catch(() => {});
  await titleField.fill(title);
  // Return moves focus to the body before the keyboard toolbar can cover it.
  await titleField.press('Enter');
  const bodyField = screen.getByRole('textbox', { name: 'ページの本文', exact: true });
  await expect(bodyField).toBeFocused();
  // Fill the focused editor directly: keystroke typing a URL can leave an IME
  // composition that later surfaces in another field.
  await bodyField.fill(body);
  await finishDocumentEditor(screen);
  const search = screen.getByTestId('collection.search.input');
  for (let attempt = 0; attempt < 4 && !(await search.isVisible().catch(() => false)); attempt++) {
    const searchButton = screen.getByRole('button', { name: 'ライブラリを検索', exact: true });
    if (await searchButton.isVisible().catch(() => false)) await searchButton.tap();
    await new Promise(resolve => setTimeout(resolve, 350));
  }
  await expect(search).toBeVisible();
  await stableBounds(search);
  await tapControl(screen, search).catch(() => {});
  await search.fill(title);
  await search.press('Enter');
  await expect.poll(async () => await screen.getByRole('keyboard').isVisible().catch(() => false)).toBe(false);
  const row = screen.getByRole('button', { name: new RegExp('^' + escaped(title) + '、') }).first();
  await expect(row).toBeVisible({ timeout: 15_000 });
  await row.longPress({ duration: 800 });
  // Let the system context menu finish its presentation before choosing an item.
  await new Promise(resolve => setTimeout(resolve, 600));
  await tapControl(screen.getByRole('button', { name: 'フォルダに追加', exact: true }));
  await tapControl(screen.getByRole('button', { name: new RegExp('^(?:フォルダ、)?' + escaped(folderName)) }).first());
  await expect(row).toBeVisible();
  // The folder-drop confirmation animates for ~1.25s before the sheet closes.
  await new Promise(resolve => setTimeout(resolve, 1500));
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByTestId('library.options')).toBeVisible();
}

export async function openTasks(screen: any) {
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByRole('button', { name: 'タスク', exact: true }).last());
  await expect(screen.getByRole('button', { name: 'タスクを追加', exact: true }).last()).toBeVisible();
}

export async function openSidebarSearch(screen: any) {
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByTestId('sidebar.search'));
  const input = screen.getByRole('textbox', { visible: true }).first();
  await expect(input).toBeVisible();
  await stableBounds(input);
  await input.tap();
  await expect(input).toBeFocused();
}

export async function focusComposer(screen: any) {
  const input = screen.getByTestId('ai.composer.input');
  await expect(input).toBeVisible();
  // Deep links already autofocus. A second tap on a moving field can hit the
  // background and dismiss focus instead of focusing the composer. A hardware
  // keyboard attached to the simulator has no soft-keyboard node, so focus is
  // the reliable signal.
  let focused = false;
  try {
    await expect(input).toBeFocused({ timeout: 1_000 });
    focused = true;
  } catch {}
  if (!focused) {
    const box = await stableBounds(input);
    await screen.tapAt({ x: box.x + box.width / 2, y: box.y + box.height / 2 });
  }
  await expect(input).toBeFocused();
  // The composer expands above the keyboard; let its frame settle before fill.
  await stableBounds(input);
  return input;
}

export async function launchMemora(app: any, device: any, screen: any,
  permissions: Record<string, 'grant' | 'deny' | 'reset'> = {}) {
  // This dedicated test simulator is not Bitrig's preview. Each scenario owns
  // fresh app data; first launch goes straight to Home with no onboarding.
  await device.installApp(undefined, { reinstall: true });
  for (const [permission, state] of Object.entries(permissions)) {
    await device.setPermission(permission, state);
  }
  await app.restart();
  const menu = screen.getByLabel('メニュー').first();
  const ready = async () => {
    try { return await menu.isVisible(); } catch { return false; }
  };
  try {
    await expect.poll(ready).toBe(true);
  } catch {
    await app.restart();
    await expect.poll(ready, { timeout: 15_000 }).toBe(true);
  }
  await requireRootMenu(app, screen);
}

// simctl cannot pre-grant notification permission on this simulator runtime.
// Exercise the real first-recording prompt, discard that probe recording, and
// relaunch: the prompt leaves this simulator's accessibility bridge stale until
// a new process attaches, while the granted permission survives the relaunch.
export async function primeNotificationPermission(app: any, device: any, screen: any) {
  const { bundleId } = await device.foregroundApp();
  if (!bundleId) throw new Error('Missing bundle id before notification permission setup');
  const draftFile = recordingDraftFileIn(appDataContainer(bundleId));
  await tapControl(screen.getByRole('button', { name: '録音する', exact: true }).first());
  const allow = screen.getByRole('button', { name: '許可', exact: true });
  const pause = screen.getByRole('button', { name: '一時停止', exact: true });
  await expect.poll(async () =>
    await allow.isVisible().catch(() => false) || await pause.isVisible().catch(() => false),
  { timeout: 6_000 }).toBe(true);
  for (let attempt = 0; attempt < 5; attempt++) {
    if (!await allow.isVisible().catch(() => false)) break;
    await allow.tap().catch(() => {});
    await new Promise(resolve => setTimeout(resolve, 700));
  }
  await expect(pause).toBeVisible({ timeout: 10_000 });
  await screen.swipe({ from: { x: 220, y: 600 }, to: { x: 220, y: 200 }, duration: 500 });
  await expect(screen.getByTestId('recording.options')).toBeVisible();
  await tapControl(screen.getByTestId('recording.options'));
  await tapControl(screen.getByText('録音を破棄', { exact: true }));
  await expect(screen.getByTestId('recording.discard.confirm')).toBeVisible();
  await tapControl(screen.getByTestId('recording.discard.confirm'));
  await expect.poll(() => existsSync(draftFile), { timeout: 10_000 }).toBe(false);
  await app.restart();
  await requireRootMenu(app, screen);
  await expect(screen.getByRole('button', { name: /録音を続けています/ })).not.toBeVisible();
}

export async function requireRootMenu(app: any, screen: any) {
  const menu = screen.getByLabel('メニュー').first();
  try {
    await expect(menu).toBeVisible({ timeout: 4_000 });
  } catch {
    // After a fresh install the simulator sometimes exposes only the app
    // container even with Library visible. Relaunch once to reattach the driver.
    await app.restart();
    await expect(menu).toBeVisible();
  }
}

export async function scrollToControl(screen: any, control: any, frame?: { minimumY: number; maximumY: number }, header?: any) {
  // A section header pins under the navigation bar once the page scrolls, and
  // content keeps moving beneath it: a control that reads as on screen there is
  // still covered and takes no tap. Measure from the pinned edge when it is.
  const visibleTop = async () => {
    if (!frame) return 300;
    const pinned = header ? await header.boundingBox() : null;
    return pinned && pinned.y < 400
      ? Math.max(frame.minimumY, pinned.y + pinned.height)
      : frame.minimumY;
  };
  const settles = async () => {
    try {
      if (!await control.isVisible()) return false;
      if (!frame) return true;
      const box = await control.boundingBox();
      return !!box && box.y >= await visibleTop() && box.y + box.height <= frame.maximumY;
    } catch {
      return false;
    }
  };
  if (await settles()) return;
  // Swipe inside the band between the page header and the fixed bottom
  // controls. A gesture that starts over a floating action never reaches the
  // scroll view, and a downward drag at the page's top reverses the zoom
  // navigation transition and leaves the screen entirely.
  const band = async () => {
    const top = frame ? (await visibleTop()) + 24 : 300;
    let bottom = frame ? frame.maximumY - 24 : 620;
    if (!frame) {
      // A keyboard owns the bottom of the screen; a gesture that runs into it
      // is refused rather than scrolling the page behind it.
      try {
        const keyboard = screen.getByRole('keyboard');
        const box = await keyboard.isVisible() ? await keyboard.boundingBox() : null;
        if (box) bottom = Math.min(bottom, box.y - 24);
      } catch {}
    }
    const travel = Math.max(120, Math.min(bottom - top - 40,
      frame ? Math.min(420, frame.maximumY - top - 80) : 400));
    return { top, bottom, travel };
  };
  for (let attempt = 0; attempt < 12; attempt++) {
    if (await settles()) return;
    const { bottom, travel } = await band();
    await screen.swipe({ from: { x: 215, y: bottom }, to: { x: 215, y: bottom - travel }, duration: 500 });
  }
  // Coming back only in short steps inside the content band, so a sheet is
  // never dragged down from its top bar and a clipped top row can be revealed.
  for (let attempt = 0; attempt < 12; attempt++) {
    if (await settles()) return;
    const { top, bottom, travel } = await band();
    const start = frame ? Math.min(top + 80, bottom - 60) : top;
    const end = Math.min(bottom, start + Math.max(60, travel / 3));
    await screen.swipe({ from: { x: 215, y: start }, to: { x: 215, y: end }, duration: 500 });
  }
  await expect(control).toBeVisible();
}

// The gallery lives under the diagnostics topic, not among ordinary preferences.
export async function openSettingsGallery(screen: any) {
  const diagnostics = screen.getByTestId('settings.category.diagnostics').first();
  await scrollToControl(screen, diagnostics);
  await tapControl(screen, diagnostics);
  const gallery = screen.getByRole('button', { name: '状態と復旧UIを確認', exact: true });
  await scrollToControl(screen, gallery);
  await tapControl(screen, gallery);
}

// A restart can leave the driver attached to the closing scene for a moment.
// Wait for the root again, relaunching once, before driving the tab bar.
export async function restartToLibrary(app: any, screen: any) {
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
}
