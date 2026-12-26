import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { seedSummaryFixture } from './summary-fixture-helpers';
import { scrollToControl, tapControl, tapTab } from './ui-helpers';
import { readMeetings, sql } from './sqlite-fixture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

// Configure the supported provider explicitly, without a key or generation.
// This dedicated simulator starts with fresh data; its default is on-device.
test('summary processing mode is separate from detail and never regenerates on selection', { timeout: 240_000 }, async ({ app, device, screen }) => {
  const { database, summary, raw, title } = await seedSummaryFixture(app, device, screen);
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
  await tapControl(screen.getByTestId('meeting.summary.regenerate'));
  await tapControl(screen.getByTestId('summary.advanced'));
  const mode = screen.getByRole('button', { name: /^処理方法、/ });
  await scrollToControl(screen, mode);
  await expect(mode).toHaveAccessibleName(/標準/);
  // 詳しさ (detail) stays on 標準 while 処理方法 (processing mode) changes.
  const detail = screen.getByRole('button', { name: '標準', exact: true });
  await expect(detail).toBeSelected();
  for (const choice of ['速く', 'じっくり', '標準']) {
    await tapControl(mode);
    await tapControl(screen.getByRole('button', { name: choice, exact: true }).last());
    await expect(mode).toHaveAccessibleName(new RegExp(choice));
    await expect(detail).toBeSelected();
    const records = readMeetings(database)!;
    expect(records[0].summary).toBe(summary);
    expect(records[0].transcript[0].text).toBe(raw);
  }
  await app.screenshot('summary-mode-standard-light');
  const engine = screen.getByTestId('summary.engineChoice');
  await scrollToControl(screen, engine);
  const engineBounds = await engine.boundingBox();
  expect(engineBounds).not.toBeNull();
  await expect(screen.getByTestId('summary.destination')).toHaveText(/DeepSeek · api.deepseek.com/);
  await device.setAppearance('dark');
  await app.screenshot('summary-mode-standard-dark');
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }));
  const pending = sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraPendingSummaryJobs';");
  expect(pending === '' || JSON.parse(pending).length === 0).toBe(true);
});
