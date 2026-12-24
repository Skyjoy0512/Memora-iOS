import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openSettingsGallery, openTasks, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql } from './sqlite-fixture-helpers';
import { seedSummaryFixture } from './summary-fixture-helpers';

test('first launch opens Home directly with no onboarding and no backup reminder', { timeout: 120_000 }, async ({ app, device, screen }) => {
  await device.installApp(undefined, { reinstall: true });
  await app.restart();
  await expect(screen.getByTestId('root.tab.home')).toBeSelected();
  await expect(screen.getByRole('button', { name: 'スキップ', exact: true })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '要約済み音声のサンプルを見る', exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'AIを設定', exact: true })).toBeVisible();
  await expect(screen.getByTestId('home.backup.reminder')).toHaveCount(0);
  await app.restart();
  await requireRootMenu(app, screen);
  await expect(screen.getByTestId('root.tab.home')).toBeSelected();
});

test('summary streaming preview replaces cumulative snapshots and hides the data marker', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await openSettingsGallery(screen);
  const link = screen.getByRole('button', { name: '要約のストリーミング（表示確認）', exact: true });
  await scrollToControl(screen, link);
  await tapControl(link);
  await expect(screen.getByTestId('summary.streaming')).toBeVisible();
  await expect(screen.getByText('作成中', { exact: true })).toBeVisible();
  const next = screen.getByTestId('summary.streaming.next');
  await tapControl(next);
  await expect(screen.getByText('予算は12万円。').first()).toBeVisible();
  await tapControl(next);
  await expect(screen.getByText(/来週共有する。/).first()).toBeVisible();
  await tapControl(next);
  await expect(screen.getByText(/<memora/)).toHaveCount(0);
  await expect(screen.getByText(/予算は12万円。[\s\S]*予算は12万円。/)).toHaveCount(0);
  await tapControl(next);
  await expect(screen.getByText(/<memora-data>/)).toHaveCount(0);
  await expect(screen.getByText(/予算は12万円。[\s\S]*予算は12万円。/)).toHaveCount(0);
  await expect(screen.getByText(/来週共有する。/).first()).toBeVisible();
  await app.screenshot('summary-streaming-preview');
});

test('deadline candidate tap applies the suggested due date and clears the suggestion', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openTasks(screen);
  const title = 'deadline-' + randomUUID().slice(0, 8);
  await tapControl(screen.getByRole('button', { name: 'タスクを追加', exact: true }).last());
  await screen.getByPlaceholder('すること').fill(title);
  await tapControl(screen.getByRole('button', { name: '追加', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first()).toBeVisible();
  const identity = await device.foregroundApp();
  await device.closeApp();
  const database = isolatedDatabase(title, identity.bundleId!, 'memoraTasks');
  const tasks = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraTasks';"));
  const task = tasks.find((value: any) => value.title === title);
  if (!task) throw new Error('Seeded task missing');
  const suggested = Date.UTC(2027, 0, 4, 12) / 1000 - 978307200;
  task.dueDatePhrase = '再来週月曜';
  task.suggestedDueDate = suggested;
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraTasks',X'${Buffer.from(JSON.stringify(tasks)).toString('hex')}',0);`);
  await app.restart();
  await requireRootMenu(app, screen);
  await openTasks(screen);
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first());
  const apply = screen.getByTestId('task.applySuggestedDueDate');
  await scrollToControl(screen, apply);
  await expect(apply).toBeVisible();
  await tapControl(apply);
  await expect(apply).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect.poll(() => {
    const stored = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraTasks';"));
    return stored.find((value: any) => value.title === title);
  }).toMatchObject({ dueDate: suggested });
  const saved = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraTasks';"))
    .find((value: any) => value.title === title);
  expect(saved.suggestedDueDate ?? null).toBeNull();
});

test('cancelled backup share leaves the last backup timestamp unchanged', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const data = screen.getByTestId('settings.category.data').first();
  await scrollToControl(screen, data);
  await tapControl(data);
  const backup = screen.getByText('バックアップ', { exact: true }).first();
  await scrollToControl(screen, backup);
  await tapControl(backup);
  await expect(screen.getByText('最後のバックアップ: まだありません', { exact: true }).last()).toBeVisible();
  const write = screen.getByRole('button', { name: 'バックアップを書き出す', exact: true });
  await scrollToControl(screen, write);
  await tapControl(write);
  await expect(screen.getByRole('button', { name: /^(Close|閉じる)$/, visible: true }).first())
    .toBeVisible({ timeout: 60_000 });
  await tapControl(screen.getByRole('button', { name: /^(Close|閉じる)$/, visible: true }).first());
  const status = screen.getByText('最後のバックアップ: まだありません', { exact: true }).last();
  await scrollToControl(screen, status);
  await expect(status).toBeVisible();
  await app.restart();
  await requireRootMenu(app, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const dataAgain = screen.getByTestId('settings.category.data').first();
  await scrollToControl(screen, dataAgain);
  await tapControl(dataAgain);
  const backupAgain = screen.getByText('バックアップ', { exact: true }).first();
  await scrollToControl(screen, backupAgain);
  await tapControl(backupAgain);
  await expect(screen.getByText('最後のバックアップ: まだありません', { exact: true }).last()).toBeVisible();
});

test('Home backup reminder appears with records and opens Backup directly', { timeout: 180_000 }, async ({ app, device, screen }) => {
  const { title } = await seedSummaryFixture(app, device, screen);
  await tapControl(screen.getByTestId('BackButton').first());
  await tapTab(screen, 'ホーム');
  const reminder = screen.getByTestId('home.backup.reminder');
  await expect(reminder).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'バックアップがまだありません', exact: true }));
  await expect(screen.getByText('バックアップの状態', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('settings.profile')).toHaveCount(0);
  const write = screen.getByRole('button', { name: 'バックアップを書き出す', exact: true });
  await scrollToControl(screen, write);
  await expect(write).toBeVisible();
});
