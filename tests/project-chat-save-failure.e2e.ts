import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql } from './sqlite-fixture-helpers';

// A rejected chat write must keep the old stored thread and show the failure
// instead of pretending success; retrying after the store recovers keeps one
// updated thread and survives a cold restart.
test('project chat save failure keeps the previous title and retries cleanly', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'ChatSaveFail-' + randomUUID().slice(0, 8);
  const folderName = `保存失敗確認 ${marker}`;
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(folderName);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  await device.closeApp();

  const base = Date.now() / 1000 - 978307200;
  const folder = { id: randomUUID(), name: folderName, symbol: 'folder', sortOrder: 0,
    includesSubfoldersInAI: true, createdAt: base - 3600, updatedAt: base - 3600 };
  const thread = { id: randomUUID(), projectID: folder.id, title: '保存前のチャット',
    createdAt: base - 1000, updatedAt: base - 1000, messages: [] };
  sql(database, 'BEGIN IMMEDIATE; ' + [
    ['memoraSpaces', [folder]],
    ['memoraProjectChats.v2', [thread]],
  ].map(([key, value]) => `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('${key}',X'${Buffer.from(JSON.stringify(value)).toString('hex')}',0);`).join(' ') + ' COMMIT;');

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + folderName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  const row = screen.getByRole('button', { name: /^保存前のチャット/ }).first();
  await expect(row).toBeVisible();
  await row.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: '名前を変更', exact: true }));
  const field = screen.getByPlaceholder('チャット名');
  await expect(field).toBeVisible();
  await tapControl(screen, field);
  await tapControl(screen, field).catch(() => {});
  await field.fill('保存されない名前');

  const trigger = 'reject_chat_save_' + randomUUID().replaceAll('-', '');
  sql(database, `CREATE TRIGGER ${trigger} BEFORE INSERT ON documents WHEN NEW.key='memoraProjectChats.v2' BEGIN SELECT RAISE(ABORT, 'isolated chat save failure'); END;`);
  const storedThreads = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraProjectChats.v2';"));
  try {
    await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
    await expect(screen.getByText('保存できませんでした', { exact: true })).toBeVisible();
    await expect(screen.getByRole('button', { name: '閉じる', exact: true }).last()).toBeVisible();
    await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
    // The alert may dismiss the sheet; either way the old title stays shown
    // and the rejected edit is not claimed as saved.
    const sheetStillOpen = await field.isVisible();
    if (sheetStillOpen) {
      await expect(field).toHaveValue('保存されない名前');
    } else {
      await expect(screen.getByRole('button', { name: /^保存前のチャット/ }).first()).toBeVisible();
    }
    expect(storedThreads()).toHaveLength(1);
    expect(storedThreads()[0].title).toBe('保存前のチャット');
    expect(sheetStillOpen || !(await screen.getByRole('button', { name: /^保存されない名前/ }).first().isVisible())).toBe(true);
  } finally {
    sql(database, `DROP TRIGGER IF EXISTS ${trigger};`);
  }

  if (!(await field.isVisible())) {
    const current = screen.getByRole('button', { name: /^保存前のチャット/ }).first();
    await current.longPress({ duration: 800 });
    await tapControl(screen.getByRole('button', { name: '名前を変更', exact: true }));
    const retryField = screen.getByPlaceholder('チャット名');
    await expect(retryField).toBeVisible();
    await tapControl(retryField);
    await tapControl(screen, retryField).catch(() => {});
    await retryField.fill('保存されない名前');
  }
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByPlaceholder('チャット名')).not.toBeVisible();
  await expect(screen.getByRole('button', { name: /^保存されない名前/ }).first()).toBeVisible();
  await expect.poll(storedThreads).toHaveLength(1);
  expect(storedThreads()[0].title).toBe('保存されない名前');

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + folderName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '、') }).first());
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await expect(screen.getByRole('button', { name: /^保存されない名前/ }).first()).toBeVisible();
  expect(storedThreads()).toHaveLength(1);
});
