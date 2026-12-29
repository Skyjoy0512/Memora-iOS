import { randomUUID } from 'node:crypto';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { focusComposer, launchMemora, openTasks, requireRootMenu, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql } from './sqlite-fixture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('workflow polish: task planning, active filters and completion remain clear', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openTasks(screen);
  await tapControl(screen, screen.getByRole('button', { name: 'タスクを追加', exact: true }).last());
  await tapControl(screen, screen.getByPlaceholder('すること')).catch(() => {});
  await screen.getByPlaceholder('すること').fill('Review proposal');
  await tapControl(screen, screen.getByRole('button', { name: '追加', exact: true }));
  const row = screen.getByRole('button', { name: /^Review proposal、/ });
  await tapControl(screen, row);
  await tapControl(screen, screen.getByLabel('進み具合'));
  await tapControl(screen, screen.getByRole('button', { name: '相手待ち', exact: true }));
  const planned = screen.getByRole('switch', { name: '取り組む日を設定', exact: true });
  await tapControl(screen, planned);
  await expect(planned).toBeChecked();
  await tapControl(screen, screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByPlaceholder('タイトル')).not.toBeVisible();
  await expect(row).toBeVisible();
  await app.screenshot('tasks-planned-light');
  // SwiftUI exposes the combined row first, then its visible context text.
  await expect(screen.getByTestId(/^task.context\./).last()).toHaveText(/相手待ち · 取り組む日/);
  await tapControl(screen, screen.getByLabel('タスクを絞り込み'));
  await tapControl(screen, screen.getByRole('button', { name: '相手待ち', exact: true }));
  await expect(screen.getByTestId('tasks.activeFilters').first()).toBeVisible();
  await expect(row).toBeVisible();
  await tapControl(screen, screen.getByLabel('タスクを絞り込み'));
  await tapControl(screen, screen.getByRole('button', { name: '今日取り組む', exact: true }));
  await device.setAppearance('dark');
  await app.screenshot('tasks-active-filters-dark');
  await tapControl(screen, screen.getByLabel('絞り込みを解除'));
  await expect(screen.getByTestId('tasks.activeFilters').first()).not.toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: /を完了にする$/ }));
  await tapControl(screen, screen.getByLabel('タスクを絞り込み'));
  await tapControl(screen, screen.getByRole('button', { name: '相手待ち', exact: true }));
  await expect(screen.getByText('条件に合うタスクはありません')).toBeVisible();
  await tapControl(screen, screen.getByLabel('絞り込みを解除'));
  await tapControl(screen, screen.getByRole('button', { name: '完了', exact: true }));
  await expect(row).toBeVisible();
  await expect(screen.getByTestId(/^task.context\./)).not.toBeVisible();
  await app.restart();
  await requireRootMenu(app, screen);
  await openTasks(screen);
  await tapControl(screen, screen.getByRole('button', { name: '完了', exact: true }));
  await expect(row).toBeVisible();
});

async function openLibrary(device: any, screen: any) {
  await device.openLink('memora://projects');
  const open = screen.getByRole('button', { name: '開く', exact: true });
  if (await open.isVisible()) await tapControl(screen, open);
  await expect(screen.getByTestId('library.options')).toBeVisible();
}

test('workflow polish: project rename keeps edits until confirmed and saves from keyboard', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openLibrary(device, screen);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill('Polish project');
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await tapControl(screen, screen.getByLabel('Polish projectの操作'));
  await tapControl(screen, screen.getByRole('button', { name: '名前を変更', exact: true }));
  const name = screen.getByPlaceholder('フォルダ名');
  await expect(name).toBeFocused();
  await expect(screen.getByRole('button', { name: '保存', exact: true })).toBeDisabled();
  await tapControl(screen, name).catch(() => {});
  await name.fill('Renamed project');
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '編集を続ける', exact: true }));
  await expect(name).toHaveValue('Renamed project');
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '変更を破棄', exact: true }));
  await expect(screen.getByLabel('Polish projectの操作')).toBeVisible();
  await tapControl(screen, screen.getByLabel('Polish projectの操作'));
  await tapControl(screen, screen.getByRole('button', { name: '名前を変更', exact: true }));
  await tapControl(screen, name).catch(() => {});
  await name.fill('   ');
  await expect(screen.getByRole('button', { name: '保存', exact: true })).toBeDisabled();
  await tapControl(screen, name).catch(() => {});
  await name.fill('Renamed project');
  await tapControl(screen, screen.getByRole('keyboard').getByTestId('Done'));
  await expect(screen.getByLabel('Renamed projectの操作')).toBeVisible();
  await app.screenshot('project-renamed-light');
  await app.restart();
  await openLibrary(device, screen);
  await expect(screen.getByLabel('Renamed projectの操作')).toBeVisible();
  await device.setAppearance('dark');
  await app.screenshot('project-renamed-dark');
});

test('workflow polish: empty mail drafts return to Ask AI without clearing its draft', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'Ask AI');
  const input = await focusComposer(screen);
  await tapControl(screen, input).catch(() => {});
  await input.fill('Keep this draft for later.');
  await screen.tapAt({ x: 220, y: 260 });
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByRole('button', { name: '成果物', exact: true }));
  await tapControl(screen, screen.getByLabel('新しく作る'));
  await tapControl(screen, screen.getByRole('button', { name: 'メール下書き', exact: true }));
  await expect(screen.getByText('下書きはありません', { exact: true })).toBeVisible();
  await app.screenshot('mail-drafts-empty-light');
  await device.setAppearance('dark');
  await app.screenshot('mail-drafts-empty-dark');
  await tapControl(screen, screen.getByRole('button', { name: 'Ask AIを開く', exact: true }));
  await expect(input).toHaveValue('Keep this draft for later.');
  await expect(screen.getByLabel('新しいチャット')).toHaveCount(0);
});


test('workflow polish: today sand card supports swipe completion, deletion and undo', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Today-' + randomUUID().slice(0, 8);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  await device.closeApp();

  const endOfToday = new Date();
  endOfToday.setHours(23, 59, 59, 0);
  const dueToday = endOfToday.getTime() / 1000 - 978307200;
  const completeTitle = `今日を完了 ${marker}`;
  const deleteTitle = `今日を削除 ${marker}`;
  const tasks = [
    { id: randomUUID(), title: completeTitle, isCompleted: false, dueDate: dueToday, assignee: '自分' },
    { id: randomUUID(), title: deleteTitle, isCompleted: false, dueDate: dueToday, assignee: '自分' },
  ];
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraTasks',X'${Buffer.from(JSON.stringify(tasks)).toString('hex')}',0);`);
  const storedTasks = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraTasks';"));
  const escaped = (value: string) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

  await app.restart();
  await requireRootMenu(app, screen);
  await openTasks(screen);
  const completeRow = screen.getByRole('button', { name: new RegExp('^' + escaped(completeTitle) + '、') });
  const deleteRow = screen.getByRole('button', { name: new RegExp('^' + escaped(deleteTitle) + '、') });
  await expect(completeRow).toBeVisible();
  await expect(deleteRow).toBeVisible();
  await expect(screen.getByText('今日', { exact: true }).first()).toBeVisible();
  await app.screenshot('tasks-today-light');
  await device.setAppearance('dark');
  await app.screenshot('tasks-today-dark');
  await device.setAppearance('light');

  const completeBox = await completeRow.boundingBox();
  if (!completeBox) throw new Error('Missing today row frame');
  await screen.swipe({ from: { x: 40, y: completeBox.y + completeBox.height / 2 }, to: { x: 370, y: completeBox.y + completeBox.height / 2 }, duration: 650 });
  await expect.poll(() => storedTasks().find((task: any) => task.title === completeTitle)?.isCompleted).toBe(true);
  await expect(completeRow).toHaveCount(0);

  const deleteBox = await deleteRow.boundingBox();
  if (!deleteBox) throw new Error('Missing delete row frame');
  await screen.swipe({ from: { x: 370, y: deleteBox.y + deleteBox.height / 2 }, to: { x: 40, y: deleteBox.y + deleteBox.height / 2 }, duration: 650 });
  await expect(deleteRow).toHaveCount(0);
  await expect.poll(() => storedTasks().some((task: any) => task.title === deleteTitle)).toBe(false);
  const undo = screen.getByRole('button', { name: '元に戻す', exact: true });
  await expect(undo).toBeVisible();
  await tapControl(undo);
  await expect(deleteRow).toBeVisible();
  await expect.poll(() => storedTasks().some((task: any) => task.title === deleteTitle)).toBe(true);
});
