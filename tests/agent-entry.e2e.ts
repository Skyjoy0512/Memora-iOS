import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { focusComposer, launchMemora, openSettingsGallery, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('agent entry: the task suggestion sends immediately and leaves an empty composer', { timeout: 120_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'Ask AI');
  await tapControl(screen.getByTestId('ai.suggestion.tasks'));
  await expect(screen.getByText(/参照できる記録から決定事項と次にやることを整理/).first()).toBeVisible();
  await app.screenshot('ask-ai-task-suggestion-sent');
  await expect(screen.getByTestId('ai.agentSuggestions')).not.toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toHaveValue('Memoraに話しかける');
  await expect(screen.getByLabel('新しいチャット')).toBeEnabled();
});

test('agent entry: suggestions stage an editable request without sending', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'Ask AI');
  await expect(screen.getByTestId('ai.agentSuggestions')).toBeVisible();
  await expect(screen.getByTestId(/^ai.suggestion\./)).toHaveCount(3);
  await app.screenshot('agent-suggestions-light');
  await device.setAppearance('dark');
  await app.screenshot('agent-suggestions-dark');
  await tapControl(screen, screen.getByTestId('ai.suggestion.mail'));
  const input = screen.getByTestId('ai.composer.input');
  await expect(input).toHaveValue(/宛先は推測せず/);
  const stagedDraft = await input.inputValue();
  await expect(screen.getByRole('button', { name: '送信', exact: true })).toBeVisible();
  await expect(screen.getByLabel('新しいチャット')).toBeDisabled();
  await app.screenshot('agent-suggestion-draft');
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'Ask AI');
  await expect(input).toHaveValue(/宛先は推測せず/);
  await expect(screen.getByLabel('新しいチャット')).toBeDisabled();
  await expect(screen.getByTestId('ai.agentSuggestions')).not.toBeVisible();
  await expect(input).toHaveValue(stagedDraft);
  await expect(screen.getByLabel('新しいチャット')).toBeDisabled();
});

test('agent entry: chat attachment sheet preserves the draft, keyboard and attachment routes', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'Ask AI');
  const input = await focusComposer(screen);
  await input.fill('添付メニューを開いても残す下書き');
  await tapControl(screen, screen.getByTestId('ai.composer.add'));
  for (const name of ['カメラ', '写真', 'ファイル', '最近の写真を表示']) {
    await expect(screen.getByRole('button', { name, exact: true })).toBeVisible();
  }
  await expect(screen.getByRole('switch', { name: 'Webで検索', exact: true })).toBeVisible();
  await app.screenshot('agent-native-attachment-menu');
  await tapControl(screen, screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await expect(input).toBeFocused();
  await expect(input).toHaveValue('添付メニューを開いても残す下書き');
  await expect(screen.getByLabel('新しいチャット')).toBeDisabled();
  await input.pressSequentially(' @');
  await expect(screen.getByLabel('候補を閉じる')).toBeVisible();
});

test('agent entry: device hub separates Omi pairing from other devices and exported imports', { timeout: 150_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByTestId('recorder.toolbarStatus'));
  await expect(screen.getByTestId('device.select.omi')).toBeVisible();
  await expect(screen.getByTestId('device.select.other')).toBeVisible();
  await expect(screen.getByText('Omiデバイスと接続', { exact: true })).toBeVisible();
  await expect(screen.getByText('Bluetoothで検索', { exact: true })).toBeVisible();
  await app.screenshot('agent-recorder-hub');
  await tapControl(screen.getByTestId('device.select.other'));
  await expect(screen.getByText('その他のデバイス', { exact: true }).last()).toBeVisible();
  await expect(screen.getByText(/Bluetoothレコーダーの直接接続はまだ対応していません/)).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());

  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await tapControl(screen.getByTestId('settings.category.recording'));
  const external = screen.getByRole('button', { name: /^外部レコーダー/ }).first();
  await scrollToControl(screen, external);
  await tapControl(external);
  await expect(screen.getByTestId('recorder.omi')).toBeVisible();
  await expect(screen.getByTestId('recorder.plaud')).toBeVisible();
  await expect(screen.getByTestId('recorder.other')).toBeVisible();
  await expect(screen.getByText('書き出した音声を取り込む', { exact: true })).toBeVisible();
  await app.screenshot('external-recorder-settings');
  await tapControl(screen.getByTestId('recorder.plaud'));
  await expect(screen.getByText(/PLAUDアプリで録音を開き/)).toBeVisible();
  await device.setAppearance('dark');
  await app.screenshot('plaud-import-dark');
  await tapControl(screen.getByTestId('BackButton'));
  await tapControl(screen.getByTestId('recorder.other'));
  await expect(screen.getByTestId('recorder.importAudio')).toBeVisible();
  await expect(screen.getByText(/レコーダーやボイスメモから音声を「ファイル」に保存/)).toBeVisible();
  await app.screenshot('recorder-generic-import-dark');
});

test('agent entry: recorder review states time out, retry and stop without claiming a connection', { timeout: 150_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await openSettingsGallery(screen);
  const reviewEntry = screen.getByRole('button', { name: '外部レコーダーの状態（表示確認）', exact: true });
  await scrollToControl(screen, reviewEntry);
  await tapControl(reviewEntry);
  await tapControl(screen.getByRole('button', { name: '候補なしの検索', exact: true }));
  await expect(screen.getByRole('button', { name: 'キャンセル', exact: true })).toBeVisible();
  await expect(screen.getByText('デバイスを探しています', { exact: true })).toBeVisible();
  await app.screenshot('omi-review-scanning');
  await expect(screen.getByRole('button', { name: 'もう一度検索する', exact: true })).toBeVisible({ timeout: 22_000 });
  await expect(screen.getByText('デバイスが見つからない場合', { exact: true })).toBeVisible();
  await app.screenshot('omi-review-empty');
  await tapControl(screen.getByRole('button', { name: 'もう一度検索する', exact: true }));
  await expect(screen.getByRole('button', { name: 'キャンセル', exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'キャンセル', exact: true }));
  await expect(screen.getByTestId('device.select.omi')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());

  await tapControl(screen.getByRole('button', { name: '接続中', exact: true }));
  await expect(screen.getByText('接続しています…', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'キャンセル', exact: true }));
  await expect(screen.getByTestId('device.select.omi')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());

  await tapControl(screen.getByRole('button', { name: 'Bluetoothオフ', exact: true }));
  await expect(screen.getByText('Bluetoothがオフです', { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'もう一度検索する', exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }));
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());

  await tapControl(screen.getByRole('button', { name: 'アクセス未許可', exact: true }));
  await expect(screen.getByText('Bluetoothへのアクセスが必要です', { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: '設定を開く', exact: true })).toBeVisible();
});
