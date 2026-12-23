import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, scrollToControl, tapControl, tapTab } from './ui-helpers';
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
  await screen.getByPlaceholder('例：開発定例会').fill(marker);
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
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const data = screen.getByTestId('settings.category.data');
  await scrollToControl(screen, data);
  await tapControl(data);
  const journalRow = screen.getByRole('button', { name: /^保管された記録/ });
  await scrollToControl(screen, journalRow);
  await expect(journalRow).toBeVisible();
  await tapControl(screen, journalRow);
  const entry = screen.getByText('Archive entry survives the journal tab', { exact: true });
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
  await title.fill('Archive entry edited');
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await app.restart();
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const dataAgain = screen.getByTestId('settings.category.data');
  await scrollToControl(screen, dataAgain);
  await tapControl(dataAgain);
  const editedJournalRow = screen.getByRole('button', { name: /^保管された記録/ });
  await scrollToControl(screen, editedJournalRow);
  await tapControl(screen, editedJournalRow);
  await expect(screen.getByText('Archive entry edited', { exact: true })).toBeVisible();
});

test('the journal archive row stays hidden when there are no stored entries', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.category.journal')).toHaveCount(0);
  const data = screen.getByTestId('settings.category.data');
  await scrollToControl(screen, data);
  await tapControl(data);
  await expect(screen.getByText('移動と滞在を自動で記録', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('カレンダーの予定を表示', { exact: true })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: /^保管された記録/ })).toHaveCount(0);
});
