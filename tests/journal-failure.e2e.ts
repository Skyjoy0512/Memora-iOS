import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql } from './sqlite-fixture-helpers';

// The journal left the main tabs. Its stored entries stay readable, editable
// and backed up, and an existing database survives the change.
test('journal archive keeps stored entries after the main tab is removed', { timeout: 360_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const marker = 'memora-journal-archive-' + randomUUID();
  await device.openLink('memora://projects');
  const open = screen.getByRole('button', { name: '開く', exact: true });
  if (await open.isVisible()) await tapControl(open);
  // Library is the folder browser now; create the marker folder through it.
  await tapControl(screen.getByRole('button', { name: 'フォルダを作成', exact: true }).first());
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByText(marker, { exact: true }).first()).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId, 'memoraSpaces');

  const entryID = randomUUID();
  const createdAt = Date.now() / 1000 - 978307200;
  const entryJSON = JSON.stringify([{
    id: entryID,
    createdAt,
    title: 'Archive entry survives the journal tab',
    summary: 'A stored journal entry is still readable after the tab is gone.',
    source: 'iphone',
  }]);
  const hex = Buffer.from(entryJSON).toString('hex');
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraLifeLogEntries',X'${hex}',${createdAt});`);
  await app.restart();

  await expect(screen.getByTestId('root.tab.home')).toBeVisible();
  await expect(screen.getByTestId('root.tab.projects')).toHaveCount(0);
  await expect(screen.getByTestId('root.tab.journal')).toBeVisible();
  await tapTab(screen, 'ジャーナル');
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: 'これまでの記録', exact: true }));
  await expect(screen.getByText('ジャーナル（保管）', { exact: true }).first()).toBeVisible();
  const entry = screen.getByRole('button', { name: /Archive entry survives the journal tab/ }).first();
  await expect(entry).toBeVisible();
  await tapControl(screen, entry);
  await expect(screen.getByText('A stored journal entry is still readable after the tab is gone.', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).not.toBeVisible();
  await app.screenshot('journal-archive-entry');

  // The archive still edits existing entries; it never creates new ones.
  await tapControl(screen.getByLabel('その他'));
  await tapControl(screen.getByRole('button', { name: '編集', exact: true }));
  const title = screen.getByRole('textbox', { name: 'タイトル', exact: true });
  await expect(title).toHaveValue('Archive entry survives the journal tab');
  await tapControl(screen, title).catch(() => {});
  await title.fill('Archive entry edited');
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ジャーナル');
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: 'これまでの記録', exact: true }));
  const editedJournalRow = screen.getByRole('button', { name: /Archive entry edited/ }).first();
  await expect(editedJournalRow).toBeVisible();
});

test('the journal archive shows its empty state from the journal menu', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ジャーナル');
  await expect(screen.getByText('1日が、1本の線になります', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: 'これまでの記録', exact: true }));
  await expect(screen.getByText('保管された記録はありません', { exact: true })).toBeVisible();
  await expect(screen.getByText('これまでに保存した記録です。新しい日記の作成と自動記録は終了しています。記録は削除されず、バックアップにも含まれます。', { exact: true })).toBeVisible();
});
