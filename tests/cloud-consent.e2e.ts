import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { focusComposer, launchMemora, scrollToControl, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

async function openSettings(screen: any) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
}

async function category(screen: any, id: string) {
  for (let i = 0; i < 5 && !(await screen.getByTestId('settings.profile').first().isVisible().catch(() => false)); i++) {
    await screen.swipe({ from: { x: 195, y: 280 }, to: { x: 195, y: 660 }, duration: 450 });
  }
  const row = screen.getByTestId(`settings.category.${id}`).first();
  await scrollToControl(screen, row);
  await tapControl(row);
}

async function openAIServices(screen: any) {
  const advanced = screen.getByTestId('settings.ai.advanced').first();
  await scrollToControl(screen, advanced);
  await tapControl(advanced);
  const services = screen.getByTestId('settings.ai.services').first();
  await scrollToControl(screen, services);
  await tapControl(services);
}

async function backToSettingsRoot(screen: any) {
  for (let i = 0; i < 5; i++) {
    if (await screen.getByTestId('settings.profile').first().isVisible().catch(() => false)) return;
    await tapControl(screen.getByTestId('BackButton').first());
    await new Promise(resolve => { setTimeout(resolve, 400); });
  }
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
}

async function removeExistingKey(screen: any) {
  const existingKey = screen.getByRole('button', { name: '保存済みのキーを変更', exact: true });
  if (!(await existingKey.isVisible().catch(() => false))) return;
  await tapControl(existingKey);
  await expect(screen.getByText('APIキー', { exact: true }).last()).toBeVisible();
  const deleteKey = screen.getByRole('button', { name: 'キーを削除', exact: true });
  for (let i = 0; i < 4 && !(await deleteKey.isVisible().catch(() => false)); i++) {
    await screen.swipe({ from: { x: 195, y: 700 }, to: { x: 195, y: 370 }, duration: 450 });
    await new Promise(resolve => { setTimeout(resolve, 300); });
  }
  await expect(deleteKey).toBeVisible();
  await tapControl(deleteKey);
  await expect(screen.getByText('AIサービスとモデル', { exact: true }).last()).toBeVisible();
}

test('cloud AI consent is asked at key registration and first use after revocation, and refusal never sends', { timeout: 360_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSettings(screen);
  await category(screen, 'aiModel');
  await openAIServices(screen);
  await expect(screen.getByText('AIサービスとモデル', { exact: true }).last()).toBeVisible();
  // The simulator keeps Keychain items across reinstalls; remove a key left
  // by an earlier run so this journey always starts from key registration.
  await removeExistingKey(screen);
  await tapControl(screen.getByRole('button', { name: 'キーを入れる', exact: true }));
  await expect(screen.getByText('APIキー', { exact: true }).last()).toBeVisible();
  const keyField = screen.getByPlaceholder('sk-…');
  await expect(keyField).toBeVisible();
  await keyField.fill('sk-test-not-a-real-key-0000');

  // First save asks for consent; refuse and the key is not stored.
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }).last());
  const sheet = () => screen.getByTestId('cloudConsent.sheet');
  await expect(sheet()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText('DeepSeekへ送る前に確認します', { exact: true })).toBeVisible();
  await expect(screen.getByText('質問や依頼の文', { exact: true })).toBeVisible();
  await expect(screen.getByText('選んだ記録の本文・要約', { exact: true })).toBeVisible();
  await expect(screen.getByText('添付した資料や写真から読み取った文字', { exact: true })).toBeVisible();
  await expect(screen.getByText('選んでいない記録', { exact: true })).toBeVisible();
  await expect(screen.getByText('音声ファイルそのもの', { exact: true })).toBeVisible();
  await expect(screen.getByText('パスワードやAPIキー', { exact: true })).toBeVisible();
  await expect(screen.getByText(/ロックと外部送信/)).toBeVisible();
  await tapControl(screen.getByTestId('cloudConsent.cancel'));
  await expect(sheet()).not.toBeVisible();
  await expect(screen.getByText('保存済みのキーがあります', { exact: true })).not.toBeVisible();
  await expect(screen.getByPlaceholder('sk-…')).toBeVisible();

  // Save again and agree: the key is stored and the consent sheet closes.
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }).last());
  await expect(sheet()).toBeVisible();
  await expect(screen.getByRole('button', { name: '同意して使う', exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'やめる', exact: true })).toBeVisible();
  await tapControl(screen.getByTestId('cloudConsent.agree'));
  await expect(sheet()).not.toBeVisible();
  await expect(screen.getByText('AIサービスとモデル', { exact: true }).last()).toBeVisible();
  await expect(screen.getByRole('button', { name: '保存済みのキーを変更', exact: true })).toBeVisible();

  // Revoke the company's permission in ロックと外部送信.
  await backToSettingsRoot(screen);
  await category(screen, 'privacy');
  const revoke = screen.getByTestId('privacy.consent.revoke.deepSeek');
  for (let i = 0; i < 8 && !(await revoke.isVisible().catch(() => false)); i++) {
    await screen.swipe({ from: { x: 195, y: 520 }, to: { x: 195, y: 240 }, duration: 450 });
    await new Promise(resolve => { setTimeout(resolve, 350); });
  }
  await expect(revoke).toBeVisible();
  await expect(screen.getByText('クラウドAIへの送信の同意', { exact: true })).toBeVisible();
  await scrollToControl(screen, revoke);
  await tapControl(revoke);
  await expect(screen.getByText('同意を取り消しますか？', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '取り消す', exact: true }));
  await expect(screen.getByTestId('privacy.consent.revoke.deepSeek')).toHaveCount(0);
  await expect(screen.getByText('まだ同意した会社はありません。クラウドAIを初めて使うときに確認します。', { exact: true })).toBeVisible();
  await expect(screen.getByText(/取り消しただけでは送信しません/)).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('settings')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());
  await expect(screen.getByTestId('settings')).not.toBeVisible();

  // First cloud use with the existing key asks again; refuse and nothing is sent.
  await tapTab(screen, 'Ask AI');
  const input = await focusComposer(screen);
  await input.fill('この記録を短くまとめて');
  await tapControl(screen.getByTestId('ai.composer.send'));
  await expect(sheet()).toBeVisible({ timeout: 20_000 });
  await expect(screen.getByText('DeepSeekへ送る前に確認します', { exact: true })).toBeVisible();
  await expect(screen.getByText('要約する文字起こし', { exact: true })).toHaveCount(0);
  await tapControl(screen.getByTestId('cloudConsent.cancel'));
  await expect(sheet()).not.toBeVisible();
  await expect(screen.getByText(/送信をやめました。内容は送信していません。/).last()).toBeVisible({ timeout: 20_000 });
  await expect(screen.getByText('DeepSeekへ送る前に確認します', { exact: true })).toHaveCount(0);

  // Remove the fake key so later journeys on this simulator start unconfigured.
  await openSettings(screen);
  await category(screen, 'aiModel');
  await openAIServices(screen);
  await expect(screen.getByText('AIサービスとモデル', { exact: true }).last()).toBeVisible();
  await removeExistingKey(screen);
});
