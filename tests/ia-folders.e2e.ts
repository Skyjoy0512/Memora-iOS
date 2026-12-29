import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { randomUUID } from 'node:crypto';
import { launchMemora, openFolderAddMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, readMeetings, sql } from './sqlite-fixture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const options = (screen: any) => screen.getByTestId('library.options');

async function createFolder(screen: any, name: string) {
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByText(name, { exact: true }).first()).toBeVisible();
}

/** Opens the folder menu on the Library root. */
async function openFolderMenu(screen: any, name: string) {
  await tapControl(screen.getByLabel(`${name}の操作`).first());
}

async function openFolder(screen: any, name: string) {
  await tapControl(screen.getByRole('button', { name: new RegExp(`^${name}、`) }).first());
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true }).first()).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
}

function spacesIn(database: string): any[] {
  const raw = sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';");
  return raw ? JSON.parse(raw) : [];
}

function seedMeeting(database: string, title: string, spaceID: string) {
  const createdAt = Date.now() / 1000 - 978307200;
  const meeting = JSON.stringify([{
    id: randomUUID(), title, createdAt, duration: 1800,
    source: 'recording', status: { ready: {} },
    summary: 'フォルダ検証の議事録です。', keyPoints: [], decisions: [],
    openQuestions: [], transcript: [], spaceID,
  }]);
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraMeetings',X'${Buffer.from(meeting).toString('hex')}',${createdAt});`);
  return createdAt;
}

test('folders keep a subfolder across a restart and promote it when the parent is deleted', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'E2E親フォルダ-' + randomUUID().slice(0, 8);
  await createFolder(screen, marker);

  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'サブフォルダを作成', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill('定例会');
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await selectFolderSection(screen, 'ファイル');
  await expect(screen.getByText('定例会', { exact: true }).first()).toBeVisible();

  await app.restart();
  await tapTab(screen, 'ライブラリ');
  await openFolder(screen, marker);
  await expect(screen.getByText('定例会', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());

  await openFolderMenu(screen, marker);
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await expect(screen.getByText(marker, { exact: true })).toHaveCount(0);
  await expect(screen.getByText('定例会', { exact: true }).first()).toBeVisible();
});

test('one meeting can appear in two folders, and removing one link keeps the other', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const first = 'E2E-A-' + randomUUID().slice(0, 8);
  const second = 'E2E-B-' + randomUUID().slice(0, 8);
  await createFolder(screen, first);
  await tapControl(screen.getByTestId('BackButton').first());
  await createFolder(screen, second);
  await tapControl(screen.getByTestId('BackButton').first());

  const identity = await device.foregroundApp();
  const database = isolatedDatabase(first, identity.bundleId, 'memoraSpaces');
  const folderA = spacesIn(database).find((space: any) => space.name === first);
  if (!folderA) throw new Error('The first folder was not saved');
  const title = '複数所属の議事録-' + randomUUID().slice(0, 8);
  seedMeeting(database, title, folderA.id);
  await app.restart();

  await tapTab(screen, 'ライブラリ');
  await openFolder(screen, first);
  const row = screen.getByRole('button', { name: new RegExp(`^${title}、`) });
  await expect(row).toBeVisible();
  await row.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: 'フォルダに追加', exact: true }));
  await tapControl(screen.getByRole('button', { name: new RegExp(`^フォルダ、${second}`) }));
  await expect(screen.getByRole('button', { name: new RegExp(`^${title}、`) })).toBeVisible();

  await tapControl(screen.getByTestId('BackButton').first());
  await openFolder(screen, second);
  const sharedRow = screen.getByRole('button', { name: new RegExp(`^${title}、`) });
  await expect(sharedRow).toBeVisible();
  await sharedRow.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: 'フォルダから外す', exact: true }));
  await expect(screen.getByText(title, { exact: true })).toHaveCount(0);

  await tapControl(screen.getByTestId('BackButton').first());
  await openFolder(screen, first);
  await expect(screen.getByRole('button', { name: new RegExp(`^${title}、`) })).toBeVisible();
  const stored = readMeetings(database) ?? [];
  expect(stored).toHaveLength(1);
  expect(String(stored[0].spaceID).toLowerCase()).toBe(String(folderA.id).toLowerCase());

  // Deleting the folder keeps the meeting, which becomes unfiled.
  await tapControl(screen.getByTestId('BackButton').first());
  await openFolderMenu(screen, first);
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await tapControl(screen.getByRole('button', { name: /^未分類、/ }).first());
  await expect(screen.getByRole('button', { name: new RegExp(`^${title}、`) })).toBeVisible();
});

test('folder search includes descendant folders and stays inside the folder it was opened in', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const rootName = 'E2E-Search-' + randomUUID().slice(0, 8);
  await createFolder(screen, rootName);

  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'サブフォルダを作成', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill('定例会');
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await selectFolderSection(screen, 'ファイル');
  await expect(screen.getByText('定例会', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());

  const identity = await device.foregroundApp();
  const database = isolatedDatabase(rootName, identity.bundleId, 'memoraSpaces');
  const spaces = spacesIn(database);
  const root = spaces.find((space: any) => space.name === rootName);
  if (!root) throw new Error('The search folder was not saved');
  const child = spaces.find((space: any) =>
    space.parentFolderID && String(space.parentFolderID).toLowerCase() === String(root.id).toLowerCase());
  if (!child) throw new Error('The subfolder was not saved');

  const marker = '階層検索-' + randomUUID().slice(0, 8);
  const title = '親からも子からも見つかる議事録 ' + marker;
  seedMeeting(database, title, child.id);
  await app.restart();

  await tapTab(screen, 'ライブラリ');
  const result = () => screen.getByRole('button', { name: new RegExp(`^${title}`) });

  // Library-wide search finds it.
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }).first());
  const librarySearch = screen.getByTestId('collection.search.input');
  await tapControl(librarySearch);
  await librarySearch.pressSequentially(marker);
  await expect(result()).toBeVisible();
  await tapControl(screen.getByTestId('collection.search.cancel'));

  // The parent folder includes its subfolder in search.
  await openFolder(screen, rootName);
  await tapControl(screen.getByRole('button', { name: '検索', exact: true }).first());
  const folderSearch = screen.getByTestId('collection.search.input');
  await tapControl(folderSearch);
  await folderSearch.pressSequentially(marker);
  await expect(result()).toBeVisible();
  await tapControl(screen.getByTestId('collection.search.cancel'));

  // The subfolder finds its own file.
  await openFolder(screen, '定例会');
  await tapControl(screen.getByRole('button', { name: '検索', exact: true }).first());
  const childSearch = screen.getByTestId('collection.search.input');
  await tapControl(childSearch);
  await childSearch.pressSequentially(marker);
  await expect(result()).toBeVisible();
  await app.screenshot('folder-search-descendants');
});
