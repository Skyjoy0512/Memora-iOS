import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, primeNotificationPermission, tapControl, tapTab } from './ui-helpers';
import { captureTitled } from './visual-capture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 850) => new Promise<void>(resolve => { setTimeout(resolve, ms); });

async function revealInScrollView(screen: any, control: any, minY = 120, maxY = 560) {
  for (let attempt = 0; attempt < 26; attempt++) {
    if (await control.isVisible().catch(() => false)) {
      const box = await control.boundingBox().catch(() => null);
      if (box && box.y >= minY && box.y + box.height <= maxY) return;
      if (box && box.y < minY) {
        // Small steps back down so a row that overshot the band comes back.
        await screen.swipe({ from: { x: 187, y: 300 }, to: { x: 187, y: 440 }, duration: 400 });
        await settle(250);
        continue;
      }
    }
    await screen.swipe({ from: { x: 187, y: 390 }, to: { x: 187, y: 250 }, duration: 400 });
    await settle(250);
  }
  await expect(control).toBeVisible();
}

async function scrollToTop(screen: any) {
  for (let attempt = 0; attempt < 8; attempt++) {
    await screen.swipe({ from: { x: 187, y: 180 }, to: { x: 187, y: 560 }, duration: 420 });
  }
  await settle(500);
}

async function backToRoot(screen: any) {
  for (let attempt = 0; attempt < 6; attempt++) {
    const menu = screen.getByLabel('メニュー').first();
    if (await menu.isVisible().catch(() => false)) return;
    const back = screen.getByTestId('BackButton').first();
    if (await back.isVisible().catch(() => false)) await back.tap().catch(() => {});
    await settle(450);
  }
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
}

async function openSidebarDestination(screen: any, name: string) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name, exact: true }).last());
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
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

async function openSampleFromHome(screen: any, title: string) {
  await tapTab(screen, 'ホーム');
  await scrollToTop(screen);
  const escaped = title.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const row = screen.getByRole('button', { name: new RegExp('^' + escaped + '、') }).first();
  await revealInScrollView(screen, row, 120, 560);
  await tapControl(row);
  await expect(screen.getByTestId('BackButton').first()).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByText(title, { exact: true }).last()).toBeVisible();
  await settle(900);
}

async function captureBoth(app: any, device: any, screen: any, name: string) {
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(650);
    expect(await captureTitled(app, screen, `${name}-${appearance}`)).toBe(true);
  }
  await device.setAppearance('light');
}

test('visual regression: empty Home/Tasks and processing/error states', { timeout: 600_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);

  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await tapTab(screen, 'ホーム');
    await expect(screen.getByText('最初の会議を録ってみましょう', { exact: true })).toBeVisible();
    await expect(screen.getByRole('button', { name: '録音する', exact: true })).toBeVisible();
    await expect(screen.getByRole('button', { name: 'AIを設定', exact: true })).toHaveCount(0);
    await settle();
    expect(await captureTitled(app, screen, `qa-home-empty-${appearance}`)).toBe(true);

    await openSidebarDestination(screen, 'タスク');
    await expect(screen.getByText('タスクはまだありません', { exact: true })).toBeVisible();
    await settle();
    expect(await captureTitled(app, screen, `qa-tasks-empty-${appearance}`)).toBe(true);
    await backToRoot(screen);
  }
  await device.setAppearance('light');

  await tapTab(screen, 'ライブラリ');
  await addScreenReviewSamples(screen);

  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);

    await openSampleFromHome(screen, '04 文字起こし中（サンプル）');
    expect(await captureTitled(app, screen, `qa-transcribing-${appearance}`)).toBe(true);
    await backToRoot(screen);

    await openSampleFromHome(screen, '05 要約中（サンプル）');
    expect(await captureTitled(app, screen, `qa-summarizing-${appearance}`)).toBe(true);
    await backToRoot(screen);

    await openSampleFromHome(screen, '07 文字起こし失敗（サンプル）');
    await expect(screen.getByText('うまくいきませんでした', { exact: true })).toBeVisible();
    expect(await captureTitled(app, screen, `qa-error-${appearance}`)).toBe(true);
    await backToRoot(screen);
  }
  await device.setAppearance('light');
});

test('visual regression: recording sheet normal, paused and large states', { timeout: 360_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen, { microphone: 'grant' });
  await primeNotificationPermission(app, device, screen);

  await tapControl(screen.getByLabel('追加メニュー').first());
  await tapControl(screen.getByRole('button', { name: '録音する', exact: true }));
  await expect(screen.getByRole('button', { name: '一時停止', exact: true })).toBeVisible();
  await settle(900);

  await captureBoth(app, device, screen, 'qa-recording-normal');

  await tapControl(screen.getByRole('button', { name: '一時停止', exact: true }));
  await expect(screen.getByRole('button', { name: '再開', exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-recording-paused');

  await tapControl(screen.getByRole('button', { name: '再開', exact: true }));
  await expect(screen.getByRole('button', { name: '一時停止', exact: true })).toBeVisible();
  await settle(500);
  await screen.swipe({ from: { x: 187, y: 600 }, to: { x: 187, y: 210 }, duration: 500 });
  await expect(screen.getByTestId('recording.options')).toBeVisible();
  await captureBoth(app, device, screen, 'qa-recording-large');

  await tapControl(screen.getByTestId('recording.options'));
  await tapControl(screen.getByText('録音を破棄', { exact: true }));
  await expect(screen.getByTestId('recording.discard.confirm')).toBeVisible();
  await tapControl(screen.getByTestId('recording.discard.confirm'));
  await expect(screen.getByTestId('recording.discard.confirm')).not.toBeVisible();
});
