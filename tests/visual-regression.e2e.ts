import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

// Deterministic static-content captures for visual regression comparisons.
// The visual baselines cover only these fresh-install primary surfaces; dynamic
// record dates/clock are excluded by the manifest's declared masks.
test('visual regression: empty Library, Ask AI and Settings in light and dark', { timeout: 180_000 }, async ({ app, device, screen }) => {
  const settle = () => new Promise<void>(resolve => { setTimeout(resolve, 900); });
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
});
