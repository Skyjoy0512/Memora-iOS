import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openTasks, tapControl, tapTab, openSettingsGallery } from './ui-helpers';

// Fast checks that launch the app and read the screen. No model calls.
test('first launch opens Home immediately and survives a normal restart', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await expect(screen.getByTestId('root.tab.home')).toBeSelected();
  await expect(screen.getByRole('button', { name: 'スキップ', exact: true })).toHaveCount(0);
  await app.restart();
  await expect(screen.getByTestId('root.tab.home')).toBeSelected();
});

test('the app opens on Home', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await expect(screen.getByTestId('root.tab.home')).toBeSelected();
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
});

test('the tabs switch between Home, Library and Ask AI', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  await tapTab(screen, 'Ask AI');
  await expect(screen.getByRole('button', { name: '履歴', exact: true })).toBeVisible();
  await tapTab(screen, 'ホーム');
  await expect(screen.getByTestId('root.tab.home')).toBeSelected();
  await expect(screen.getByTestId('recorder.toolbarStatus')).toBeVisible();
});

test('the side menu lists the main destinations', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await screen.getByLabel('メニュー').tap();
  for (const title of ['ホーム', 'ライブラリ', 'Ask AI', 'マーケットプレイス', 'タスク', '成果物', '人物']) {
    await expect(screen.getByText(title, { exact: true }).first()).toBeVisible();
  }
  await expect(screen.getByTestId('sidebar.settings')).toBeVisible();
});

test('the top navigation controls are round', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const label of ['メニュー']) {
    const box = await screen.getByLabel(label).first().boundingBox();
    if (!box) throw new Error(`${label} has no frame`);
    expect(Math.abs(box.width - box.height)).toBeLessThanOrEqual(4);
  }
  const status = await screen.getByTestId('recorder.toolbarStatus').boundingBox();
  if (!status) throw new Error('recorder status has no frame');
  expect(Math.abs(status.width - status.height)).toBeLessThanOrEqual(4);
});

test('the capture control opens the shared create actions', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen, screen.getByLabel('追加メニュー').first());
  await expect(screen.getByRole('button', { name: '録音する', exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: '音声を取り込む', exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'メモと資料を追加', exact: true })).toBeVisible();
  await app.screenshot('capture-menu');
});

test('the tools hub reaches skills, templates and connectors', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByRole('button', { name: 'マーケットプレイス', exact: true }));
  for (const label of ['スキル', 'テンプレート', '連携']) {
    await expect(screen.getByRole('button', { name: label, exact: true }).first()).toBeVisible();
  }
  await tapControl(screen, screen.getByRole('button', { name: 'スキル', exact: true }));
  await expect(screen.getByRole('button', { name: 'スキル', exact: true, selected: true })).toBeVisible();
  await app.screenshot('tools-hub');
});

test('Settings opens from the side menu', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await screen.getByLabel('メニュー').tap();
  await screen.getByTestId('sidebar.settings').tap();
  await expect(screen.getByText('録音と要約').first()).toBeVisible();
  await expect(screen.getByText('文字起こし', { exact: true }).first()).toBeVisible();
});

test('the footer settings control opens settings', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await screen.getByLabel('メニュー').tap();
  await screen.getByTestId('sidebar.settings').tap();
  await expect(screen.getByText('録音と要約').first()).toBeVisible();
});

test('the journal owns its tab and opens the first-run page without a create action', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await expect(screen.getByTestId('root.tab.projects')).toHaveCount(0);
  await expect(screen.getByText('記録を追加')).toHaveCount(0);
  await expect(screen.getByTestId('root.tab.home')).toBeVisible();
  await expect(screen.getByTestId('root.tab.files')).toBeVisible();
  await expect(screen.getByTestId('root.tab.journal')).toBeVisible();
  await expect(screen.getByTestId('root.tab.askAI')).toBeVisible();
  await tapTab(screen, 'ジャーナル');
  await expect(screen.getByText('1日が、1本の線になります', { exact: true })).toBeVisible();
});

test('the tasks list opens from the side menu', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openTasks(screen);
  await expect(screen.getByText('タスクはまだありません')).toBeVisible();
  await expect(screen.getByText('未完了')).toBeVisible();
});

/// Scrolls the current screen up until the text is on it, so a long list can be
/// reached without a model call.
async function scrollToText(screen: any, text: string) {
  for (let i = 0; i < 10; i++) {
    if (await screen.getByText(text).first().isVisible()) return;
    await screen.swipe({ from: { x: 215, y: 700 }, to: { x: 215, y: 300 }, duration: 500 });
  }
  throw new Error(`could not scroll to ${text}`);
}

test('the structured answer example renders the comparison table and Row', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await screen.getByLabel('メニュー').tap();
  await screen.getByTestId('sidebar.settings').tap();
  await openSettingsGallery(screen);
  await scrollToText(screen, '構造化回答（表示の確認）');
  await tapControl(screen.getByRole('button', { name: '構造化回答（表示の確認）', exact: true }));
  await expect(screen.getByText('選択肢の比較')).toBeVisible();
  await expect(screen.getByText('候補').first()).toBeVisible();
  await app.screenshot('structured-answer-table');
  await scrollToText(screen, '午前の件数');
  await expect(screen.getByText('午後の件数')).toBeVisible();
  await app.screenshot('structured-answer-row');
});

test('the structured answer example replays its streaming state', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await screen.getByLabel('メニュー').tap();
  await screen.getByTestId('sidebar.settings').tap();
  await openSettingsGallery(screen);
  await scrollToText(screen, '構造化回答（表示の確認）');
  await tapControl(screen.getByRole('button', { name: '構造化回答（表示の確認）', exact: true }));
  await screen.getByText('ストリーミングを確認').tap();
  await expect(screen.getByText('表示を停止')).toBeVisible();
});

test('the source list and progress fixture renders', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await screen.getByLabel('メニュー').tap();
  await screen.getByTestId('sidebar.settings').tap();
  await openSettingsGallery(screen);
  await scrollToText(screen, '資料・進捗の表示確認');
  await tapControl(screen, screen.getByRole('button', { name: '資料・進捗の表示確認', exact: true }));
  await expect(screen.getByText('根拠一覧（通常）')).toBeVisible();
  await expect(screen.getByText('WeeklySync 定例（9/29）').first()).toBeVisible();
  await scrollToText(screen, '進捗（一部完了・内訳あり）');
  await expect(screen.getByText('4件中1件が完了')).toBeVisible();
});
