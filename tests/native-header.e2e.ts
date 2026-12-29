import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openSidebarSearch, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('native header: recorder status opens the real hub and search lives in the sidebar', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const options = screen.getByTestId('library.options');
  await expect(options).toBeVisible();
  await expect(screen.getByTestId('recorder.toolbarStatus')).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '検索', exact: true })).not.toBeVisible();
  await app.screenshot('native-library-header-light');
  await device.setAppearance('dark');
  await app.screenshot('native-library-header-dark');
  await tapControl(screen, options);
  const status = screen.getByTestId('recorder.toolbarStatus');
  await expect(status).toBeVisible();
  await expect(status).toHaveAccessibleName('録音デバイス、未接続');
  await tapControl(screen, status);
  await expect(screen.getByTestId('device.select.omi')).toBeVisible();
  await expect(screen.getByTestId('device.select.other')).toBeVisible();
  await expect(screen.getByRole('button', { name: 'Omi、Omiデバイスと接続', exact: true })).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '閉じる', exact: true }));
  await expect(options).toBeVisible();
  await openSidebarSearch(screen);
  await expect(screen.getByTestId('collection.search.input')).toBeFocused();
  await expect(screen.getByTestId('ai.composer.input')).not.toBeVisible();
  await expect(screen.getByLabel('追加メニュー', { exact: true })).not.toBeVisible();
  await app.screenshot('native-library-sidebar-search');
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
  await expect(options).toBeVisible();
});

test('native header: library sidebar search preserves its destination', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await openSidebarSearch(screen);
  const query = screen.getByTestId('collection.search.input');
  await expect(query).toBeFocused();
  await tapControl(screen, query).catch(() => {});
  await query.fill('存在しないライブラリの検索');
  await expect(screen.getByTestId('ai.composer.input')).not.toBeVisible();
  await app.screenshot('native-library-sidebar-search-query');
  await tapControl(screen, screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
});

test('native header: Ask AI sidebar search retains the existing chat actions', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'Ask AI');
  await openSidebarSearch(screen);
  await expect(screen.getByText('会話を検索', { exact: true })).toBeVisible();
  // Native search replaces the sheet toolbar while editing. Leave search
  // mode before using the sheet's real Done action.
  const closeSearch = screen.getByRole('button', { name: 'close', exact: true });
  if (await closeSearch.isVisible()) await tapControl(screen, closeSearch);
  await tapControl(screen, screen.getByRole('button', { name: '完了', exact: true }));
  await expect(screen.getByRole('button', { name: '履歴', exact: true })).toBeVisible();
  await expect(screen.getByLabel('新しいチャット')).toHaveCount(0);
});

test('native header: the empty Library has a folder action and the capture menu opens a note', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByText('ライブラリは空です', { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'フォルダを作成', exact: true }).last()).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '追加メニュー', exact: true }));
  await expect(screen.getByRole('button', { name: '音声を取り込む', exact: true })).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: 'ノートと資料を追加', exact: true }));
  await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '閉じる', exact: true }));
  await expect(screen.getByTestId('library.options')).toBeVisible();
});
