import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { isolatedDatabase } from './sqlite-fixture-helpers';
import { launchMemora, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const options = (screen: any) => screen.getByTestId('library.options');

function exactText(value: string) {
  return new RegExp('^' + value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '(?:、|$)');
}

async function backToLibraryRoot(screen: any) {
  const back = screen.getByTestId('BackButton').first();
  for (let attempt = 0; attempt < 3 && await back.isVisible(); attempt++) {
    await tapControl(screen, back);
  }
  await expect(options(screen)).toBeVisible();
}

async function createRootFolder(screen: any, name: string) {
  await backToLibraryRoot(screen);
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await screen.getByPlaceholder('例：開発定例会').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(options(screen)).toBeVisible();
}

async function folderBox(screen: any, name: string) {
  const control = screen.getByRole('button', { name: exactText(name) }).first();
  await expect(control).toBeVisible();
  const box = await control.boundingBox();
  if (!box) throw new Error(`Missing folder frame for ${name}`);
  return box;
}

async function openFolderMenu(screen: any, name: string) {
  await tapControl(screen, screen.getByLabel(`${name}の操作`).first());
}

async function orderedFolders(screen: any, names: string[]) {
  const boxes = await Promise.all(names.map(async (name) => ({ name, box: await folderBox(screen, name) })));
  return boxes.sort((a, b) =>
    Math.abs(a.box.y - b.box.y) <= 2 ? a.box.x - b.box.x : a.box.y - b.box.y
  ).map((item) => item.name);
}

test('folder grid switches to list, persists the choice, pins, sorts and renames', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const names = ['Folder Alpha', 'Folder Beta', 'Folder Gamma', 'Folder Delta'];
  for (const name of names) await createRootFolder(screen, name);

  // Default grid: two cards per row and each card stays well under half the screen.
  const initialBoxes = await Promise.all(names.map((name) => folderBox(screen, name)));
  const topRow = initialBoxes.filter((box) => Math.abs(box.y - Math.min(...initialBoxes.map((item) => item.y))) <= 2);
  const secondRow = initialBoxes.filter((box) => !topRow.includes(box));
  expect(topRow).toHaveLength(2);
  expect(secondRow).toHaveLength(2);
  expect(Math.abs(topRow[0].x - topRow[1].x)).toBeGreaterThan(100);
  expect(Math.min(...secondRow.map((box) => box.y))).toBeGreaterThan(topRow[0].y + topRow[0].height);
  for (const box of initialBoxes) expect(box.width).toBeLessThan(230);
  await app.screenshot('folder-grid-light');

  // List mode uses the full row width and survives a cold restart.
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: 'リスト表示', exact: true }));
  const listAlpha = await folderBox(screen, names[0]);
  expect(listAlpha.width).toBeGreaterThan(280);
  await app.screenshot('folder-list-light');
  await app.restart();
  await tapTab(screen, 'ライブラリ');
  expect((await folderBox(screen, names[0])).width).toBeGreaterThan(280);

  // Grid returns and also persists.
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: 'グリッド表示', exact: true }));
  await app.restart();
  await tapTab(screen, 'ライブラリ');
  expect((await folderBox(screen, names[0])).width).toBeLessThan(230);

  // Pinned folder moves to the first grid cell and is announced as pinned.
  await openFolderMenu(screen, names[2]);
  await tapControl(screen.getByRole('button', { name: 'ピン留め', exact: true }));
  const pinned = screen.getByRole('button', { name: /^Folder Gamma、.*ピン留め$/ }).first();
  await expect(pinned).toBeVisible();
  expect((await orderedFolders(screen, names))[0]).toBe(names[2]);

  // Name sort asc/desc keeps the pinned folder first and persists.
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '名前', exact: true }));
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '昇順', exact: true }));
  expect(await orderedFolders(screen, names)).toEqual([names[2], names[0], names[1], names[3]]);
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '降順', exact: true }));
  expect(await orderedFolders(screen, names)).toEqual([names[2], names[3], names[1], names[0]]);
  await app.restart();
  await tapTab(screen, 'ライブラリ');
  expect(await orderedFolders(screen, names)).toEqual([names[2], names[3], names[1], names[0]]);

  // Rename keeps the folder and saves from the native sheet.
  await openFolderMenu(screen, names[0]);
  await tapControl(screen.getByRole('button', { name: '名前を変更', exact: true }));
  const field = screen.getByPlaceholder('フォルダ名');
  await expect(field).toBeFocused();
  await field.fill('長い名前のプロジェクト Folder Alpha');
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: /^長い名前のプロジェクト Folder Alpha、/ }).first()).toBeVisible();

  // Library search finds the folder by name.
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }).first());
  await screen.getByTestId('collection.search.input').fill('長い名前のプロジェクト');
  await expect(screen.getByRole('button', { name: /^長い名前のプロジェクト Folder Alpha、/ }).first()).toBeVisible();
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await device.setAppearance('dark');
  await app.screenshot('folder-grid-dark');
});

test('folder selection moves and deletes folders without deleting their children', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const names = ['Select Alpha', 'Select Beta', 'Select Target', 'Select Extra'];
  for (const name of names) await createRootFolder(screen, name);

  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await expect(screen.getByText('0件を選択', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: exactText(names[0]) }).first());
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: exactText(names[1]) }).first());
  await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();
  await app.screenshot('folder-selection');
  await tapControl(screen.getByRole('button', { name: '移動', exact: true }));
  await expect(screen.getByText('2件を移動', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: names[2], exact: true }).last());
  await expect(screen.getByText('2件を移動', { exact: true })).not.toBeVisible();
  await expect(screen.getByRole('button', { name: exactText(names[0]) })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: exactText(names[1]) })).toHaveCount(0);

  await tapControl(screen.getByRole('button', { name: exactText(names[2]) }).first());
  await expect(screen.getByRole('button', { name: exactText(names[0]) })).toBeVisible();
  await expect(screen.getByRole('button', { name: exactText(names[1]) })).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());

  // Delete both root folders at once; the moved children move up to root.
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await tapControl(screen.getByRole('button', { name: exactText(names[2]) }).first());
  await tapControl(screen.getByRole('button', { name: exactText(names[3]) }).first());
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await expect(screen.getByText('選択したフォルダを削除しますか？', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }).last());
  await expect(screen.getByRole('button', { name: exactText(names[2]) })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: exactText(names[0]) })).toBeVisible();
  await expect(screen.getByRole('button', { name: exactText(names[1]) })).toBeVisible();
  await expect(screen.getByText('0件を選択', { exact: true })).not.toBeVisible();
  await app.screenshot('folder-after-bulk-delete-light');
});

test('folder list adapts to accessibility text size without horizontal overflow', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'A11yFolder-' + randomUUID().slice(0, 8);
  await createRootFolder(screen, marker);
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId, 'memoraSpaces');
  const match = database.match(/\/CoreSimulator\/Devices\/([a-f0-9-]{36})\/data\/Containers\/Data\/Application\//i);
  if (!match) throw new Error('Cannot identify isolated simulator');
  const udid = match[1];
  const size = (...args: string[]) => execFileSync('xcrun', ['simctl', 'ui', udid, 'content_size', ...args], { encoding: 'utf8' }).trim();
  const previous = size();
  try {
    size('accessibility-extra-extra-extra-large');
    const row = screen.getByRole('button', { name: exactText(marker) }).first();
    await expect(row).toBeVisible();
    const box = await row.boundingBox();
    if (!box) throw new Error('Missing accessibility folder row');
    // The grid collapses to one full-width list row, so long names wrap instead
    // of being constrained to a two-column tile.
    expect(box.width).toBeGreaterThan(280);
    expect(box.height).toBeGreaterThan(64);
    expect(box.x).toBeGreaterThanOrEqual(0);
    await app.screenshot('folder-accessibility-xxxl');
    await expect(options(screen)).toBeVisible();
    await expect(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first()).toBeVisible();
  } finally {
    size(previous);
  }
});
