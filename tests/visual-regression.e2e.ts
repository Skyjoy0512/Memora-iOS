import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 850) => new Promise<void>(resolve => { setTimeout(resolve, ms); });

async function revealInScrollView(screen: any, control: any, minY = 120, maxY = 560) {
  for (let attempt = 0; attempt < 14; attempt++) {
    if (await control.isVisible()) {
      const box = await control.boundingBox();
      if (box && box.y >= minY && box.y + box.height <= maxY) return;
    }
    await screen.swipe({ from: { x: 187, y: 430 }, to: { x: 187, y: 170 }, duration: 600 });
  }
  await expect(control).toBeVisible();
}

async function openDiagnostics(screen: any) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const diagnostics = screen.getByTestId('settings.category.diagnostics');
  await revealInScrollView(screen, diagnostics);
  await tapControl(diagnostics);
}

async function addScreenReviewSamples(screen: any) {
  await openDiagnostics(screen);
  const add = screen.getByTestId('screenReview.samples.add');
  await revealInScrollView(screen, add);
  await tapControl(add);
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
  await expect(screen.getByRole('button', { name: /^画面確認（サンプル）、/ })).toBeVisible();
}

async function addFolderReviewSamples(screen: any) {
  await openDiagnostics(screen);
  const add = screen.getByTestId('folderReview.samples.add');
  await revealInScrollView(screen, add);
  await tapControl(add);
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
  await expect(screen.getByRole('button', { name: /^事業戦略、/ }).first()).toBeVisible();
}

async function backToLibraryRoot(screen: any) {
  // The native pop transition can expose a stale back control for one read;
  // retry until the Library root's menu is actually visible.
  for (let attempt = 0; attempt < 5; attempt++) {
    const menu = screen.getByLabel('メニュー').first();
    if (await menu.isVisible().catch(() => false)) return;
    const back = screen.getByTestId('BackButton').first();
    if (await back.isVisible().catch(() => false)) {
      await back.tap().catch(() => {});
    }
    await settle(500);
  }
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
}

async function openSidebarDestination(screen: any, name: string) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name, exact: true }).last());
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
}

async function capturePopulatedState(
  app: any,
  device: any,
  screen: any,
  appearance: 'light' | 'dark',
) {
  // Home populated with the deterministic sample records.
  await tapTab(screen, 'ホーム');
  await expect(screen.getByRole('button', { name: /^01 文字起こし前（サンプル）、/ }).first()).toBeVisible();
  await settle();
  await app.screenshot(`qa-home-${appearance}`);
  await tapTab(screen, 'ライブラリ');

  // Library populated (default two-column folder grid)
  const folderRow = screen.getByRole('button', { name: /^画面確認（サンプル）、/ });
  await expect(folderRow).toBeVisible();
  await settle();
  await app.screenshot(`qa-library-populated-${appearance}`);

  // Sidebar in both appearances, including the dark drawer.
  await tapControl(screen.getByLabel('メニュー').first());
  await expect(screen.getByTestId('sidebar.settings')).toBeVisible();
  await settle();
  await app.screenshot(`qa-sidebar-${appearance}`);
  await tapControl(screen.getByRole('button', { name: 'メニューを閉じる', exact: true }));
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();

  // Pinned folder shows the pin indicator and moves to the first cell.
  await tapControl(screen.getByLabel('画面確認（サンプル）の操作').first());
  await tapControl(screen.getByRole('button', { name: 'ピン留め', exact: true }));
  await expect(screen.getByRole('button', { name: /^画面確認（サンプル）、.*ピン留め$/ }).first()).toBeVisible();
  await settle();
  await app.screenshot(`qa-library-pinned-${appearance}`);
  await tapControl(screen.getByLabel('画面確認（サンプル）の操作').first());
  await tapControl(screen.getByRole('button', { name: 'ピン留めを解除', exact: true }));

  // List mode is the same data in a full-width row.
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: 'リスト表示', exact: true }));
  await expect(screen.getByRole('button', { name: /^画面確認（サンプル）(?:、|$)/ })).toBeVisible();
  await settle();
  await app.screenshot(`qa-library-list-${appearance}`);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: 'グリッド表示', exact: true }));

  // Multiple selection keeps the folder on screen with the selection bar.
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await tapControl(screen.getByRole('button', { name: /^画面確認（サンプル）、/ }).first());
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible();
  await settle();
  await app.screenshot(`qa-library-selection-${appearance}`);
  await tapControl(screen.getByRole('button', { name: '選択を終了', exact: true }));
  await expect(screen.getByTestId('library.options')).toBeVisible();

  // Folder detail (project detail), followed by its project chat surface.
  await tapControl(screen.getByRole('button', { name: /^画面確認（サンプル）、/ }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await settle();
  await app.screenshot(`qa-folder-overview-${appearance}`);
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  await expect(screen.getByRole('button', { name: 'ファイル', exact: true, selected: true })).toBeVisible();
  await settle();
  await app.screenshot(`qa-folder-detail-${appearance}`);
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
  await settle();
  await app.screenshot(`qa-folder-chat-${appearance}`);
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  await expect(screen.getByRole('button', { name: 'ファイル', exact: true, selected: true })).toBeVisible();

  // Record detail: summary, transcript, notes
  const summaryRow = screen.getByRole('button', { name: /^06 要約済み（サンプル）/ });
  await revealInScrollView(screen, summaryRow, 130, 560);
  await tapControl(summaryRow);
  await expect(screen.getByText('06 要約済み（サンプル）', { exact: true }).last()).toBeVisible();
  await expect(screen.getByText(/公開前に録音フローの迷いを減らす/).first()).toBeVisible();
  await settle();
  await app.screenshot(`qa-meeting-summary-${appearance}`);

  await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }));
  await expect(screen.getByText(/次のリリースでは、録音を始めるまでの迷いをなくす/).first()).toBeVisible();
  await settle();
  await app.screenshot(`qa-transcript-${appearance}`);

  await tapControl(screen.getByRole('button', { name: 'ノート', exact: true }));
  await expect(screen.getByText(/画面確認用の架空データです。音声ファイルは含みません/).first()).toBeVisible();
  await settle();
  await app.screenshot(`qa-meeting-notes-${appearance}`);

  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await backToLibraryRoot(screen);
  await expect(screen.getByRole('button', { name: /^画面確認（サンプル）、/ })).toBeVisible();

  // Library search results (keyboard dismissed through onSubmit)
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }).first());
  const query = screen.getByTestId('collection.search.input');
  await expect(query).toBeFocused();
  await query.fill('サンプル');
  await query.press('Enter');
  await expect.poll(async () => await screen.getByRole('keyboard').isVisible().catch(() => false), { timeout: 5_000 }).toBe(false);
  await expect(screen.getByRole('button', { name: /^01 文字起こし前（サンプル）/ }).first()).toBeVisible();
  await expect(screen.getByText('ファイル、10件', { exact: true })).toBeVisible();
  await settle();
  await app.screenshot(`qa-search-results-${appearance}`);
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByTestId('collection.search.input')).not.toBeVisible();

  // Sidebar collections: tasks, documents, people
  await openSidebarDestination(screen, 'タスク');
  await expect(screen.getByText('サンプル：文字起こしと要約の画面を確認する', { exact: true }).last()).toBeVisible();
  await settle();
  await app.screenshot(`qa-tasks-${appearance}`);
  await backToLibraryRoot(screen);

  await openSidebarDestination(screen, '成果物');
  await expect(screen.getByText('画面確認の資料（サンプル）', { exact: true }).last()).toBeVisible();
  await settle();
  await app.screenshot(`qa-documents-${appearance}`);
  await backToLibraryRoot(screen);

  await openSidebarDestination(screen, '人物');
  await expect(screen.getByText('田中（サンプル）', { exact: true }).last()).toBeVisible();
  await settle();
  await app.screenshot(`qa-people-${appearance}`);
  await backToLibraryRoot(screen);

  // Marketplace (catalog home)
  await openSidebarDestination(screen, 'マーケットプレイス');
  await expect(screen.getByTestId('marketplace.close')).toBeVisible();
  await settle(1_200);
  await app.screenshot(`qa-marketplace-${appearance}`);
  await tapControl(screen.getByTestId('marketplace.close'));
  await expect(screen.getByTestId('marketplace.close')).not.toBeVisible();

  // Settings -> profile -> local sign-in sheet
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await tapControl(screen.getByTestId('settings.profile').first());
  const signIn = screen.getByRole('button', { name: 'サインイン、このiPhoneのみ', exact: true });
  await revealInScrollView(screen, signIn, 120, 460);
  await tapControl(signIn);
  await expect(screen.getByTestId('auth.continueLocal')).toBeVisible();
  await settle();
  await app.screenshot(`qa-auth-${appearance}`);
  await tapControl(screen.getByTestId('auth.continueLocal'));
  await tapControl(screen.getByTestId('BackButton').first());
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
  await expect(screen.getByTestId('settings.profile').first()).not.toBeVisible();

  // Ask AI saved conversation detail
  await tapTab(screen, 'Ask AI');
  await tapControl(screen.getByRole('button', { name: '履歴', exact: true }));
  await expect(screen.getByText('チャット履歴', { exact: true }).first()).toBeVisible();
  const historyRow = screen.getByRole('button', { name: /^画面確認用の会話（サンプル）/ }).last();
  await tapControl(historyRow);
  await expect(screen.getByText('回答', { exact: true }).last()).toBeVisible();
  await expect(screen.getByText(/文字起こし前・要約前・処理中・失敗・完了の記録を/).last()).toBeVisible();
  await settle();
  await app.screenshot(`qa-ask-history-${appearance}`);
  await tapControl(screen.getByTestId('BackButton').first());
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }));
  await expect(screen.getByText('チャット履歴', { exact: true })).toHaveCount(0);

  // Capture menu (FAB expanded) and close through the note sheet
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: '追加メニュー', exact: true }).first());
  await expect(screen.getByRole('button', { name: /^録音する(、|$)/ })).toBeVisible();
  await settle();
  await app.screenshot(`qa-capture-menu-${appearance}`);
  await tapControl(screen.getByRole('button', { name: /^ノートと資料を追加(、|$)/ }));
  await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
}

// Deterministic captures for visual regression comparisons. Empty surfaces
// are captured before samples are added, then the explicit DEBUG review set
// provides stable populated surfaces; fixed sample dates and manifest masks
// remove clock/battery/home-indicator chrome. Dynamic or streaming states are
// covered by interaction E2E instead of pixel baselines.
test('visual regression: empty and populated review surfaces in light and dark', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);

    await tapTab(screen, 'ライブラリ');
    await expect(screen.getByText('ライブラリは空です', { exact: true })).toBeVisible();
    await settle();
    await app.screenshot(`qa-library-empty-${appearance}`);

    await tapTab(screen, 'Ask AI');
    await expect(screen.getByTestId('ai.agentSuggestions')).toBeVisible();
    await expect(screen.getByTestId(/^ai\.suggestion\./)).toHaveCount(3);
    await settle();
    await app.screenshot(`qa-ask-empty-${appearance}`);

    await tapControl(screen, screen.getByLabel('メニュー').first());
    await tapControl(screen, screen.getByTestId('sidebar.settings'));
    await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
    await settle();
    await app.screenshot(`qa-settings-root-${appearance}`);
    await tapControl(screen, screen.getByRole('button', { name: '閉じる', exact: true }));
    await expect(screen.getByTestId('settings.profile').first()).not.toBeVisible();
  }

  await device.setAppearance('light');
  await addScreenReviewSamples(screen);
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  await capturePopulatedState(app, device, screen, 'light');

  await device.setAppearance('dark');
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await capturePopulatedState(app, device, screen, 'dark');

  // DEBUG-only dense folder review set: multiple folders, pinned and
  // long-name cards and list wrapping. These run after the single-sample
  // surfaces so existing baselines keep their scope.
  await device.setAppearance('light');
  await addFolderReviewSamples(screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await expect(screen.getByRole('button', { name: /^事業戦略、/ }).first()).toBeVisible();
    await settle();
    await app.screenshot(`qa-library-review-grid-${appearance}`);

    await tapControl(screen.getByTestId('library.options'));
    await tapControl(screen.getByRole('button', { name: 'リスト表示', exact: true }));
    await expect(screen.getByRole('button', { name: /^2026年度下期事業戦略および中期経営計画(?:、|$)/ }).first()).toBeVisible();
    await settle();
    await app.screenshot(`qa-library-review-list-${appearance}`);
    await tapControl(screen.getByTestId('library.options'));
    await tapControl(screen.getByRole('button', { name: 'グリッド表示', exact: true }));
    await expect(screen.getByRole('button', { name: /^事業戦略、/ }).first()).toBeVisible();
  }

  // Settled collapsed footer in both appearances, captured after the review
  // surfaces so their existing scroll positions and baselines stay unchanged.
  await device.setAppearance('light');
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByRole('button', { name: /^事業戦略、/ }).first()).toBeVisible();
  const homeTabRole = screen.getByRole('tab', { name: 'ホーム', exact: true });
  // Scroll to the bottom clamp so the captured offset does not depend on
  // deceleration timing; the settled footer is collapsed there.
  for (let index = 0; index < 4; index++) {
    await screen.swipe({ from: { x: 187, y: 470 }, to: { x: 187, y: 180 }, duration: 600 });
    await new Promise<void>(resolve => { setTimeout(resolve, 350); });
  }
  await new Promise<void>(resolve => { setTimeout(resolve, 1000); });
  await expect(homeTabRole).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '追加メニュー', exact: true })).toHaveCount(0);
  await settle();
  await app.screenshot('qa-scroll-collapsed-light');
  await device.setAppearance('dark');
  await settle();
  await expect(homeTabRole).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '追加メニュー', exact: true })).toHaveCount(0);
  await app.screenshot('qa-scroll-collapsed-dark');
});
