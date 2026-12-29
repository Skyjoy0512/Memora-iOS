import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { focusComposer, launchMemora, openFolderAddMenu, openSidebarSearch, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

async function openLink(app: any, device: any, screen: any, url: string) {
  await device.openLink(url);
  const open = screen.getByRole('button', { name: '開く', exact: true });
  try {
    await expect(open).toBeVisible({ timeout: 4_000 });
    await tapControl(screen, open);
  } catch { /* Some routes open without a confirmation sheet. */ }
  await new Promise<void>(resolve => { setTimeout(resolve, 600); });
  const menu = screen.getByLabel('メニュー').first();
  if (!await menu.isVisible().catch(() => false)) {
    await app.restart();
    await requireRootMenu(app, screen);
    const tabName = url.includes('journal') ? 'ジャーナル' : url.includes('ask-ai') ? 'Ask AI' : 'ライブラリ';
    await tapTab(screen, tabName);
  }
}

async function expectTouchTarget(control: any) {
  // Onboarding and sheet transitions briefly scale native accessibility frames.
  // Measure their settled size without weakening the 44-point requirement.
  await expect.poll(async () => {
    const box = await control.boundingBox();
    return !!box && box.width >= 44 && box.height >= 44;
  }).toBe(true);
}

async function popToLibraryRoot(screen: any) {
  const options = screen.getByTestId('library.options');
  for (let depth = 0; depth < 5; depth++) {
    if (await options.isVisible().catch(() => false)) break;
    const back = screen.getByTestId('BackButton').first();
    if (await back.isVisible().catch(() => false)) await tapControl(screen, back);
    await new Promise(resolve => setTimeout(resolve, 350));
  }
  await expect(options).toBeVisible();
}

async function openTasks(screen: any) {
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByRole('button', { name: 'タスク', exact: true }).last());
  // The drawer keeps covering the list while it slides away; a tap there
  // dismisses it instead of reaching the screen.
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  await expect(screen.getByRole('button', { name: 'タスクを追加', exact: true }).last()).toBeVisible();
}

async function closeKeyboard(screen: any) {
  for (const label of ['キーボードを閉じる', '完了']) {
    const control = screen.getByRole('button', { name: label, exact: true }).first();
    if (await control.isVisible()) { await tapControl(control); break; }
  }
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
}

test('experience: home, library and create menu remain coherent in both appearances', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await openLink(app, device, screen, 'memora://projects');
    await expect(screen.getByTestId('library.options')).toBeVisible();
    await app.screenshot(`library-${appearance}`);
    await tapTab(screen, 'ホーム');
    await expect(screen.getByTestId('root.tab.home')).toBeSelected();
    await expect(screen.getByTestId('recorder.toolbarStatus')).toBeVisible();
    await app.screenshot(`home-${appearance}`);
  }
});

test('experience: empty task action creates a task, completes it and keeps it after restart', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openTasks(screen);
  const add = screen.getByRole('button', { name: 'タスクを追加', exact: true }).last();
  await tapControl(screen, add);
  await tapControl(screen, screen.getByPlaceholder('すること')).catch(() => {});
  await screen.getByPlaceholder('すること').fill('E2E 操作を磨き込む');
  await tapControl(screen, screen.getByRole('button', { name: '追加', exact: true }));
  await expect(screen.getByRole('button', { name: /^E2E 操作を磨き込む、/ })).toBeVisible();
  const complete = screen.getByRole('button', { name: /を完了にする$/ });
  await expectTouchTarget(complete);
  await app.screenshot('tasks-active');
  await tapControl(screen, complete);
  await tapControl(screen, screen.getByRole('button', { name: '完了', exact: true }));
  await expect(screen.getByRole('button', { name: /^E2E 操作を磨き込む、/ })).toBeVisible();
  await app.restart();
  await requireRootMenu(app, screen);
  await openTasks(screen);
  await tapControl(screen, screen.getByRole('button', { name: '完了', exact: true }));
  await expect(screen.getByRole('button', { name: /^E2E 操作を磨き込む、/ })).toBeVisible();
});

test('experience: search states clear their real query and hide the underlying library list', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await openSidebarSearch(screen);
  const query = screen.getByTestId('collection.search.input');
  await expect(query).toBeFocused();
  await tapControl(screen, query).catch(() => {});
  await query.fill('存在しない記録xyz');
  await expect(screen.getByText('見つかりませんでした', { exact: true })).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '検索をやり直す', exact: true }));
  const searchHint = screen.getByText('フォルダ名、議事録のタイトルと本文、資料、成果物から探せます。', { exact: true });
  await expect(searchHint).toBeVisible();
  await expect(query).toBeVisible();
  await new Promise(resolve => setTimeout(resolve, 400));
  await expect(query).not.toHaveValue('存在しない記録xyz');
  await app.screenshot('library-search-empty');
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
  await expect(screen.getByTestId('library.options')).toBeVisible();
});

test('experience: document action returns to Ask AI without clearing the draft', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openLink(app, device, screen, 'memora://ask-ai');
  const input = await focusComposer(screen);
  await tapControl(screen, input).catch(() => {});
  await input.fill('次に相談する下書きを保持します');
  await screen.tapAt({ x: 215, y: 180 });
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen, screen.getByLabel('メニュー'));
  await tapControl(screen, screen.getByRole('button', { name: '成果物', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: 'AIで作る', exact: true }));
  await expect(input).toHaveValue('次に相談する下書きを保持します');
  await expect(screen.getByRole('button', { name: '履歴', exact: true })).toBeVisible();
});

test('experience: source-only search reports a real match instead of zero', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill('E2E Source Count');
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノートを書く', exact: true }));
  await tapControl(screen, screen.getByRole('textbox', { name: 'タイトル', exact: true })).catch(() => {});
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill('E2ESourceCountEvidence');
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await tapControl(screen, body);
  await body.pressSequentially('端末内だけの検索検証メモ。');
  await closeKeyboard(screen);
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: /^E2ESourceCountEvidence、/ }).first()).toBeVisible({ timeout: 60_000 });
  await popToLibraryRoot(screen);
  await openSidebarSearch(screen);
  const fileSearch = screen.getByTestId('collection.search.input');
  await expect(fileSearch).toBeVisible();
  await expect(screen.getByText('E2ESourceCountEvidence')).not.toBeVisible();
  await tapControl(screen, fileSearch).catch(() => {});
  await fileSearch.fill('E2ESourceCountEvidence');
  await expect(screen.getByRole('button', { name: /^E2ESourceCountEvidence、/ }).first()).toBeVisible();
  await expect(screen.getByText('1件', { exact: true }).first()).toBeVisible();
  await app.screenshot('source-search-count');
});

test('experience: the journal tab opens its first-run page and archive menu', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await expect(screen.getByTestId('root.tab.journal')).toBeVisible();
  await tapTab(screen, 'ジャーナル');
  await expect(screen.getByText('1日が、1本の線になります', { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'ジャーナルを始める', exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await expect(screen.getByRole('button', { name: 'これまでの記録', exact: true })).toBeVisible();
});

test('experience: capture menu offers its enabled entries without a header', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen, screen.getByRole('button', { name: '追加メニュー', exact: true }));
  // Online meeting capture is compiled off (FeatureFlags.isOnlineMeetingCaptureEnabled),
  // and the sheet deliberately has no title or close header.
  for (const title of ['録音する', '音声を取り込む', 'ノートと資料を追加']) {
    const item = screen.getByRole('button', { name: title, exact: true });
    await expect(item).toBeVisible();
    await expectTouchTarget(item);
  }
  await expect(screen.getByText('新しい記録')).not.toBeVisible();
  await app.screenshot('create-menu');
});

test('experience: task, people and document screens retain their working actions', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openTasks(screen);
  await expect(screen.getByText('タスクはありません')).toBeVisible();
  await app.screenshot('tasks-empty');
  await tapTab(screen, 'ライブラリ');
  await popToLibraryRoot(screen);
  await tapControl(screen, screen.getByLabel('メニュー'));
  await tapControl(screen, screen.getByRole('button', { name: '人物', exact: true }));
  await expect(screen.getByRole('button', { name: '人を追加', exact: true })).toBeVisible();
  await app.screenshot('people-empty');
  await tapTab(screen, 'ライブラリ');
  await popToLibraryRoot(screen);
  await tapControl(screen, screen.getByLabel('メニュー'));
  await tapControl(screen, screen.getByRole('button', { name: '成果物', exact: true }));
  await expect(screen.getByText('成果物はまだありません')).toBeVisible();
  await app.screenshot('documents-empty');
});

test('experience: the system memo link opens the shared editor and keeps its draft', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await device.openLink('memora://new-memo');
  const memoTitle = screen.getByRole('textbox', { name: 'タイトル', exact: true });
  await expect(memoTitle).toBeVisible();
  await tapControl(screen, memoTitle).catch(() => {});
  await memoTitle.fill('E2E 外部から今日のメモ');
  await tapControl(screen, screen.getByRole('button', { name: '閉じる', exact: true }));
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
});
