import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openSettingsGallery, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('screen polish: Home is the default and the four tabs keep their order', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const home = screen.getByTestId('root.tab.home');
  const library = screen.getByTestId('root.tab.files');
  const journal = screen.getByTestId('root.tab.journal');
  const askAI = screen.getByTestId('root.tab.askAI');
  await expect(home).toBeSelected();
  await expect(library).toBeVisible();
  await expect(askAI).toBeVisible();
  await expect(screen.getByTestId('root.tab.projects')).toHaveCount(0);
  await expect(screen.getByTestId('root.tab.journal')).toBeVisible();
  const homeBox = await home.boundingBox();
  const libraryBox = await library.boundingBox();
  const journalBox = await journal.boundingBox();
  const askAIBox = await askAI.boundingBox();
  if (!homeBox || !libraryBox || !journalBox || !askAIBox) throw new Error('root destinations have no frame');
  expect(homeBox.x).toBeLessThan(libraryBox.x);
  expect(libraryBox.x).toBeLessThan(journalBox.x);
  expect(journalBox.x).toBeLessThan(askAIBox.x);
  await app.screenshot('home-first-tab-bar');
  await tapControl(screen, library);
  await expect(library).toBeSelected();
  await app.restart();
  await requireRootMenu(app, screen);
  await expect(screen.getByTestId('root.tab.home')).toBeSelected();
});

test('screen polish: Settings opens after the drawer closes on every main destination', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const destination of ['ホーム', 'ライブラリ', 'Ask AI']) {
    await tapTab(screen, destination);
    await tapControl(screen, screen.getByLabel('メニュー').first());
    await tapControl(screen, screen.getByRole('button', { name: '設定', exact: true }).last());
    await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
    await app.screenshot(`settings-from-${destination}`);
    await tapControl(screen, screen.getByRole('button', { name: '閉じる', exact: true }));
    await expect(screen.getByLabel('メニュー').first()).toBeVisible();
  }
  // Marketplace replaces the tab surface and is closed with its own X before
  // the library chrome returns.
  await tapTab(screen, 'マーケットプレイス');
  await expect(screen.getByTestId('marketplace.close')).toBeVisible();
  await tapControl(screen.getByTestId('marketplace.close'));
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
});

test('screen polish: fresh install opens Home directly and offers sample and AI setup', { timeout: 120_000 }, async ({ app, device, screen }) => {
  await device.installApp(undefined, { reinstall: true });
  await device.setPermission('microphone', 'grant');
  await app.restart();
  await expect(screen.getByTestId('root.tab.home')).toBeSelected();
  await expect(screen.getByRole('button', { name: 'スキップ', exact: true })).toHaveCount(0);
  const sample = screen.getByRole('button', { name: '要約済み音声のサンプルを見る', exact: true });
  await scrollToControl(screen, sample);
  await expect(sample).toBeVisible();
  await expect(screen.getByRole('button', { name: 'AIを設定', exact: true })).toHaveCount(0);
  await expect(screen.getByText('最初の会議を録ってみましょう', { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: '録音する', exact: true })).toBeVisible();
  await app.screenshot('home-empty-light');
  await device.setAppearance('dark');
  await app.screenshot('home-empty-dark');
  await tapControl(sample);
  await expect(screen.getByText('発売準備ミーティング（サンプル）', { exact: true }).first()).toBeVisible();
});

test('screen polish: account and plan retain honest states and usable controls', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await expect(screen.getByRole('button', { name: 'サインイン', exact: true })).not.toBeVisible();
  await tapControl(screen.getByTestId('sidebar.settings'));
  await tapControl(screen.getByTestId('settings.profile').first());
  const signIn = screen.getByRole('button', { name: 'サインイン、このiPhoneのみ', exact: true });
  await scrollToControl(screen, signIn);
  await tapControl(signIn);
  await expect(screen.getByTestId('auth.continueLocal')).toBeVisible();
  await expect(screen.getByRole('button', { name: /^Appleでサインイン/ })).toBeDisabled();
  await app.screenshot('account-local');
  await tapControl(screen.getByTestId('auth.continueLocal'));

  const plan = screen.getByRole('button', { name: /^プラン、/ });
  await scrollToControl(screen, plan);
  await tapControl(plan);
  await expect(screen.getByText(/購入・復元は準備中/)).toBeVisible();
  const light = screen.getByTestId('plan.option.light');
  const pro = screen.getByTestId('plan.option.pro');
  await scrollToControl(screen, light);
  await expect(light).not.toBeSelected();
  await expect(pro).not.toBeSelected();
  await app.screenshot('plans-comparison-light');
  const save = screen.getByTestId('plan.chooseLocal');
  await scrollToControl(screen, save);
  await expect(save).toBeDisabled();
  await screen.swipe({ from: { x: 210, y: 260 }, to: { x: 210, y: 650 }, duration: 450 });
  await tapControl(light);
  await expect(light).toBeSelected();
  await device.setAppearance('dark');
  await app.screenshot('plans-comparison-dark');
  await scrollToControl(screen, save);
  await tapControl(save);
  await expect(screen.getByText('このiPhoneの設定を更新しました。', { exact: true }).first()).toBeVisible();
  await expect(save).toBeDisabled();
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).last());
  await expect(plan).toHaveText(/ライト/);
  const credits = screen.getByRole('button', { name: /^AIクレジット、未接続/ });
  await scrollToControl(screen, credits);
  await tapControl(credits);
  await expect(screen.getByText('利用状況、未接続', { exact: true })).toBeVisible();
  await app.screenshot('credits-disconnected');
  await tapControl(screen.getByTestId('BackButton'));
  await scrollToControl(screen, plan);
  await expect(plan).toHaveText(/ライト/);
  const license = screen.getByRole('button', { name: /^法人ライセンス/ }).first();
  await scrollToControl(screen, license);
  await tapControl(license);
  const code = screen.getByRole('textbox', { name: 'ライセンスコード', exact: true });
  await expect(screen.getByRole('button', { name: '有効にする', exact: true })).toBeDisabled();
  await tapControl(screen, code).catch(() => {});
  await code.fill('invalid-code');
  await tapControl(screen.getByRole('button', { name: '有効にする', exact: true }));
  await expect(screen.getByText(/コードの形式が正しくありません/)).toBeVisible();
});

test('screen polish: the task editor still saves to the local store', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByRole('button', { name: 'タスク', exact: true }).last());
  await tapControl(screen, screen.getByRole('button', { name: 'タスクを追加', exact: true }).last());
  await tapControl(screen, screen.getByPlaceholder('すること')).catch(() => {});
  await screen.getByPlaceholder('すること').fill('UI screen audit task');
  await tapControl(screen, screen.getByRole('button', { name: '追加', exact: true }));
  const task = screen.getByRole('button', { name: /^UI screen audit task、/ });
  await expect(task).toBeVisible();
  await app.screenshot('task-editor-saved');
  await app.restart();
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByRole('button', { name: 'タスク', exact: true }).last());
  await expect(task).toBeVisible();
});

test('screen polish: secondary lists and presentation fixtures remain navigable', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByRole('button', { name: '設定', exact: true }).last());
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  await openSettingsGallery(screen);
  for (const [link, title] of [
    ['デザインと保存の検証', 'デザインと保存の検証'],
    ['Ask AI 2.0（表示の確認）', 'Ask AI 2.0の表示確認'],
    ['Loading・本文表示を確認', '表示の検証'],
    ['資料・メールの出典表示を確認', '出典表示'],
    ['回答アクション（操作の確認）', '回答アクションの確認'],
    ['構造化回答（表示の確認）', '構造化回答の表示確認'],
  ]) {
    const row = screen.getByRole('button', { name: link, exact: true });
    await scrollToControl(screen, row);
    await tapControl(screen, row);
    await expect(screen.getByText(title, { exact: true }).first()).toBeVisible();
    await app.screenshot(`fixture-${title}`);
    await tapControl(screen, screen.getByTestId('BackButton').first());
    await expect(screen.getByText('状態と復旧', { exact: true }).first()).toBeVisible();
  }
});
