import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { seedSummaryFixture } from './summary-fixture-helpers';
import { scrollToControl, tapControl, tapTab } from './ui-helpers';

test('summary has one Generate action and discloses only external destinations', async ({ app, device, screen }) => {
  const { title } = await seedSummaryFixture(app, device, screen);
  // Select the supported DeepSeek provider for this local launch; no key or network call.
  const identity = await device.foregroundApp();
  await device.closeApp();
  // Keep the launch arguments on every retry; a plain restart would lose them.
  const menu = screen.getByLabel('メニュー').first();
  for (let attempt = 0; attempt < 2; attempt++) {
    await device.openApp(identity.bundleId!, { relaunch: true, launchArguments: [
      '-memora.aiEngine', 'cloud', '-memora.aiProvider', 'deepSeek',
    ] });
    try {
      await expect(menu).toBeVisible({ timeout: 15_000 });
      break;
    } catch {
      if (attempt === 1) throw new Error('App did not open with local cloud launch arguments');
    }
  }
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: /^すべてのファイル、/ }));
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + title) }).first());
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: '要約し直す', exact: true }));
  const engine = screen.getByTestId('summary.engineChoice');
  await scrollToControl(screen, engine);
  await expect(screen.getByRole('switch', { name: '文字起こしを選択したAIサービスへ送信する', exact: true })).not.toBeVisible();
  await expect(screen.getByTestId('summary.generate')).toBeEnabled();
  await expect(screen.getByTestId('summary.destination')).toHaveText(/· api\.[a-z.]+へノートを送る/);
  await app.screenshot('summary-one-tap-selected');
  await tapControl(engine);
  await tapControl(screen.getByRole('button', { name: '端末内AI', exact: true }));
  await expect(screen.getByTestId('summary.destination')).not.toBeVisible();
  await expect(screen.getByTestId('summary.generate')).toBeEnabled();
  await app.screenshot('summary-on-device');
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }));
});
