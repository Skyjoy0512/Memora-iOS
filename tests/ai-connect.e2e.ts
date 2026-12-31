import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, scrollToControl, tapControl } from './ui-helpers';
import { captureTitled } from './visual-capture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 500) => new Promise<void>(resolve => { setTimeout(resolve, ms); });

async function captureBoth(app: any, device: any, screen: any, name: string) {
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(650);
    expect(await captureTitled(app, screen, `${name}-${appearance}`)).toBe(true);
  }
  await device.setAppearance('light');
  await settle(350);
}

async function openAISettings(screen: any) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  // Let the sheet finish presenting before measuring its rows.
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  const row = screen.getByTestId('settings.category.aiModel').first();
  await scrollToControl(screen, row, { minimumY: 130, maximumY: 760 });
  await tapControl(row);
  await expect(screen.getByTestId('settings.ai.connect')).toBeVisible({ timeout: 15_000 });
}

// Nothing here reaches a provider: every key is made up, and the permission is
// refused before the app could send one.
test('pasting a key names its company, asks when it cannot tell, and sends nothing without permission', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openAISettings(screen);
  await expect(screen.getByTestId('settings.ai.chatGPT')).toBeVisible();
  await tapControl(screen.getByTestId('settings.ai.connect'));
  const field = screen.getByTestId('settings.ai.connect.key').first();
  const start = screen.getByTestId('settings.ai.connect.start').first();
  await expect(field).toBeVisible();
  await expect(start).toBeDisabled();
  await expect(screen.getByText('キーを作る', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-ai-connect-empty');

  // Paste through the screen's own PasteButton; secure-field typing is not
  // reliable on the simulator runner.
  await device.setClipboard('oc_sk_test_not_a_real_key_0000');
  await tapControl(screen.getByRole('button', { name: 'ペースト', exact: true }).first());
  await expect(screen.getByTestId('settings.ai.connect.detected').first()).toBeVisible();
  await expect(start).toBeEnabled();
  await captureBoth(app, device, screen, 'qa-ai-connect-detected');

  await tapControl(screen.getByRole('button', { name: '消す', exact: true }).first());
  await device.setClipboard('sk-test-not-a-real-key-0000');
  await tapControl(screen.getByRole('button', { name: 'ペースト', exact: true }).first());
  await expect(screen.getByText('どの会社のキーですか？', { exact: true })).toBeVisible();
  await expect(start).toBeDisabled();
  await tapControl(screen.getByRole('button', { name: /^DeepSeek/ }).first());
  await expect(start).toBeEnabled();
  await captureBoth(app, device, screen, 'qa-ai-connect-choose');

  await tapControl(start);
  await expect(screen.getByTestId('cloudConsent.sheet')).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText('DeepSeekへ送る前に確認します', { exact: true })).toBeVisible();
  await tapControl(screen.getByTestId('cloudConsent.cancel'));
  await expect(screen.getByTestId('cloudConsent.sheet')).not.toBeVisible();
  await expect(start).toBeEnabled();
  await expect(screen.getByTestId('settings.ai.connect.failure')).toHaveCount(0);
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }).first());

  const advanced = screen.getByTestId('settings.ai.advanced').first();
  await scrollToControl(screen, advanced);
  await tapControl(advanced);
  await expect(screen.getByTestId('settings.ai.bridge').first()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-ai-advanced');
});

test('a connected key shows its service and the model that will run', { timeout: 200_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  await device.closeApp();
  await device.openApp(identity.bundleId!, {
    relaunch: true,
    launchArguments: ['-MEMORA_UI_PREVIEW', 'ai-connected-fixture'],
  });
  await openAISettings(screen);
  await expect(screen.getByTestId('settings.ai.provider.openCode').first()).toBeVisible();
  await tapControl(screen.getByTestId('settings.ai.connect'));
  await expect(screen.getByText('OpenCodeとつながりました', { exact: true }).first()).toBeVisible();
  await expect(screen.getByText('DeepSeek V4.1 Flash', { exact: true }).first()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-ai-connect-done');
  await tapControl(screen.getByRole('button', { name: '使いはじめる', exact: true }).first());
  await expect(screen.getByTestId('settings.ai.connect')).toBeVisible();
});
