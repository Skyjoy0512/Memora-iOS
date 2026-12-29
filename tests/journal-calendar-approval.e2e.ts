import { expect } from 'e2e';
import { randomUUID } from 'node:crypto';
import { join } from 'node:path';
import { afterEach, test } from '@e2e-dev/mobile';
import { appDataContainer, sql } from './sqlite-fixture-helpers';
import { focusComposer, launchMemora, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setPermission('calendar', 'reset'); });

// The calendar event comes from the DEBUG-only CalendarService preview fixture.
// The cloud engine is selected without an API key, so confirming the share
// reaches the real answer path and stops honestly before any network request.
async function openJournalApproval(app: any, device: any, screen: any, question: string) {
  await launchMemora(app, device, screen, { calendar: 'grant' });
  const identity = await device.foregroundApp();
  const bundleId = identity.bundleId!;
  await device.closeApp();
  const container = appDataContainer(bundleId);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  const yesterday = Date.now() / 1000 - 978_307_200 - 86_400;
  const entries = [{
    id: randomUUID(), createdAt: yesterday, title: '前日のメモ', summary: '今日の質問には含めない記録です。',
    source: 'iphone', kind: 'memo', origin: 'manual',
  }];
  const hex = Buffer.from(JSON.stringify(entries)).toString('hex');
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraLifeLogEntries',X'${hex}',0);`);
  await device.openApp(bundleId, {
    relaunch: true,
    launchArguments: ['-MEMORA_UI_PREVIEW', 'journal-calendar-event', '-memora.aiEngine', 'cloud'],
  });
  await expect(screen.getByTestId('root.tab.journal')).toBeVisible({ timeout: 30_000 });
  await tapTab(screen, 'ジャーナル');
  const input = await focusComposer(screen);
  await tapControl(screen, input).catch(() => {});
  await input.fill(question);
  await tapControl(screen.getByTestId('ai.composer.send'));
  await expect(screen.getByText('Memoraに聞く', { exact: true })).toBeVisible({ timeout: 20_000 });
  const card = screen.getByRole('button', { name: '予定を選択中のAIへ共有を確認する', exact: true });
  await expect(card).toBeVisible({ timeout: 30_000 });
  await tapControl(card);
  await expect(screen.getByText('共有する内容: 予定名・開始/終了日時・終日設定（最大30件）。', { exact: true }).last())
    .toBeVisible({ timeout: 20_000 });
  await expect(screen.getByText(/^対象日: \d{4}-\d{2}-\d{2}$/).last()).toBeVisible();
}

test('journal calendar approval: declining omits events and returns the empty period message', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await openJournalApproval(app, device, screen, 'この日の予定を教えて');
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }).last());
  await expect(screen.getByText('この日の記録はまだありません', { exact: true }).last()).toBeVisible({ timeout: 60_000 });
  await expect(screen.getByText('予定を選択中のAIへ共有', { exact: true })).toHaveCount(0);
  await app.screenshot('journal-calendar-declined');
});

test('journal calendar approval: confirming shares the events with the cloud answer path', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await openJournalApproval(app, device, screen, 'この日の予定を教えて');
  await tapControl(screen.getByRole('button', { name: '共有する', exact: true }).last());
  await expect(screen.getByText('回答できませんでした', { exact: true }).last()).toBeVisible({ timeout: 60_000 });
  await expect(screen.getByText('APIキーが設定されていません。設定の「使うAI」でキーを保存してください。', { exact: true }).last())
    .toBeVisible({ timeout: 20_000 });
  await expect(screen.getByText('この日の記録はまだありません', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('予定を選択中のAIへ共有', { exact: true })).toHaveCount(0);
  await app.screenshot('journal-calendar-confirmed');
});
