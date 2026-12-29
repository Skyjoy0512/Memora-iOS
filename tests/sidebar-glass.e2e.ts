import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { focusComposer, launchMemora, tapControl as tap, tapTab } from './ui-helpers';

afterEach(async ({ device }) => {
  await device.setAppearance('light');
});

test('sidebar glass: supplied logo sits above auxiliary destinations in both appearances', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await tap(screen, screen.getByLabel('メニュー').first());
    const logo = screen.getByTestId('sidebar.logo');
    const marketplace = screen.getByRole('button', { name: 'マーケットプレイス', exact: true });
    await expect(logo).toBeVisible();
    await expect(marketplace).toBeVisible();
    const mark = await logo.boundingBox();
    const row = await marketplace.boundingBox();
    expect(mark).not.toBeNull();
    expect(row).not.toBeNull();
    // The compact 40pt mark, 10pt gap and 100pt wordmark share the drawer header.
    expect(mark!.width).toBeGreaterThan(140);
    expect(mark!.width).toBeLessThan(160);
    expect(mark!.height).toBeGreaterThan(17);
    expect(mark!.height).toBeLessThan(24);
    expect(mark!.y + mark!.height).toBeLessThan(row!.y);
    const search = screen.getByTestId('sidebar.search');
    await expect(search).toHaveText('ホームを検索');
    const scope = await search.boundingBox();
    expect(scope!.height).toBeGreaterThanOrEqual(44);
    expect(scope!.y + scope!.height).toBeLessThanOrEqual(row!.y);
    await expect(screen.getByTestId('sidebar.settings')).toBeVisible();
    await app.screenshot(`sidebar-logo-${appearance}`);
    await tap(screen, marketplace);
    await tap(screen, screen.getByTestId('marketplace.close'));
    await expect(screen.getByTestId('root.tab.home')).toBeSelected();
  }
});

test('sidebar glass: create menu keeps the capture choices working', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await tap(screen, screen.getByLabel('追加メニュー'));
    for (const name of ['録音する', '音声を取り込む', 'ノートと資料を追加']) {
      await expect(screen.getByRole('button', { name, exact: true })).toBeVisible();
    }
    await app.screenshot(`capture-glass-${appearance}`);
    await tap(screen, screen.getByRole('button', { name: 'ノートと資料を追加', exact: true }));
    await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible();
    await tap(screen, screen.getByRole('button', { name: '閉じる', exact: true }));
    await expect(screen.getByLabel('追加メニュー')).toBeVisible();
  }
  await tapTab(screen, 'プロジェクト');
  await tap(screen, screen.getByLabel('追加メニュー'));
  await tap(screen, screen.getByRole('button', { name: 'ノートと資料を追加', exact: true }));
  await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible();
  await tap(screen, screen.getByRole('button', { name: '閉じる', exact: true }));
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
});

test('sidebar glass: attachment glass keeps the composer mounted and preserves its draft', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const input = screen.getByTestId('ai.composer.input');
  const before = await input.boundingBox();
  await tap(screen, screen.getByLabel('添付を追加'));
  const lastAction = screen.getByRole('button', { name: 'ファイルを選択…', exact: true });
  await expect(lastAction).toBeVisible();
  await expect(input).toBeVisible();
  const field = await input.boundingBox();
  expect(field!.y).toBeCloseTo(before!.y, 0);
  expect(field!.width).toBeCloseTo(before!.width, 0);
  await app.screenshot('attachment-composer-library');
  await tap(screen, screen.getByRole('button', { name: '連携…', exact: true }));
  await expect(screen.getByText('Gmail', { exact: true }).first()).toBeVisible();
  await tap(screen, screen.getByLabel('閉じる', { exact: true }).first());
  await expect(screen.getByLabel('添付を追加')).toBeVisible();
  await tapTab(screen, 'Ask AI');
  await focusComposer(screen);
  await tap(screen, input).catch(() => {});
  await input.fill('Keep this input.');
  await device.setAppearance('dark');
  // Ask AI's composer opens the chat attachment sheet, whose paperclip names
  // that action; the sheet offers camera, photos and files, not the plugin
  // menu the Library composer opens.
  await tap(screen, screen.getByLabel(/^(添付を追加|チャットに追加)$/).first());
  await expect(screen.getByRole('button', { name: '写真', exact: true })).toBeVisible();
  await app.screenshot('attachment-composer-draft-dark');
  // The sheet covers the composer, so its draft is read once it is dismissed.
  await screen.swipe({ from: { x: 200, y: 180 }, to: { x: 200, y: 760 }, duration: 500 });
  await expect(screen.getByTestId('ai.composer.input')).toHaveValue(/Keep this input\./);
  await tap(screen, screen.getByTestId('ai.composer.input')).catch(() => {});
  await screen.getByTestId('ai.composer.input').fill('');
});
