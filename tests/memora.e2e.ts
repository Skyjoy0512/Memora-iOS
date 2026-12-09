import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openTasks, tapControl, tapTab, openSettingsGallery } from './ui-helpers';

// Fast checks that launch the app and read the screen. No model calls.
test('onboarding completion survives a normal restart', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await app.restart();
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  await expect(screen.getByRole('button', { name: 'スキップ', exact: true })).not.toBeVisible();
});

test('the app opens on the library', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
});

test('the side menu switches between library, projects and Ask AI', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  await tapTab(screen, 'Ask AI');
  await expect(screen.getByLabel('新しいチャット')).toBeVisible();
  await tapTab(screen, 'プロジェクト');
  await expect(screen.getByRole('button', { name: 'プロジェクトを作成', exact: true }).first()).toBeVisible();
});

test('the side menu lists the main destinations', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await screen.getByLabel('メニュー').tap();
  await expect(screen.getByText('プロジェクト')).toBeVisible();
  await expect(screen.getByText('マーケットプレイス')).toBeVisible();
  await expect(screen.getByText('タスク')).toBeVisible();
  await expect(screen.getByText('資料')).toBeVisible();
  await expect(screen.getByText('人物')).toBeVisible();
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
  await expect(screen.getByRole('button', { name: 'ノートを追加', exact: true })).toBeVisible();
  await app.screenshot('capture-menu');
});

test('the tools hub reaches skills, templates and connectors', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByRole('button', { name: 'マーケットプレイス', exact: true }));
  for (const label of ['スキル', '要約', 'コネクタ']) {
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
  await expect(screen.getByText('アカウント').first()).toBeVisible();
  await expect(screen.getByText('プランと利用状況').first()).toBeVisible();
});

test('the footer settings control opens settings', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await screen.getByLabel('メニュー').tap();
  await screen.getByTestId('sidebar.settings').tap();
  await expect(screen.getByText('アカウント').first()).toBeVisible();
});

test('the journal no longer owns a main tab or a create action', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await expect(screen.getByTestId('root.tab.home')).toHaveCount(0);
  await expect(screen.getByTestId('root.tab.projects')).toBeVisible();
  await expect(screen.getByText('記録を追加')).toHaveCount(0);
  await expect(screen.getByTestId('root.tab.projects')).toHaveCount(1);
});

test('the tasks list opens from the side menu', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openTasks(screen);
  await expect(screen.getByText('タスクはありません')).toBeVisible();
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
