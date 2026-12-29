import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { isolatedDatabase, sql, writeMeetings } from './sqlite-fixture-helpers';
import { launchMemora, openFolderAddMenu, requireRootMenu, scrollToControl, selectFolderSection, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const options = (screen: any) => screen.getByTestId('library.options');

function exactText(value: string) {
  return new RegExp('^' + value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '(?:、|$)');
}

async function backToLibraryRoot(screen: any) {
  const rootOptions = options(screen);
  if (await rootOptions.isVisible().catch(() => false)) return;
  const back = screen.getByTestId('BackButton').first();
  for (let attempt = 0; attempt < 3 && await back.isVisible().catch(() => false); attempt++) {
    if (await rootOptions.isVisible().catch(() => false)) break;
    await tapControl(screen, back);
  }
  await expect(rootOptions).toBeVisible();
}

async function createRootFolder(screen: any, name: string) {
  await backToLibraryRoot(screen);
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(name);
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
  await tapControl(screen.getByRole('button', { name: '並び替え', exact: true }));
  await tapControl(screen.getByRole('button', { name: '名前', exact: true }));
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '並び替え', exact: true }));
  await tapControl(screen.getByRole('button', { name: '昇順', exact: true }));
  expect(await orderedFolders(screen, names)).toEqual([names[2], names[0], names[1], names[3]]);
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '並び替え', exact: true }));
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
  await tapControl(screen, field).catch(() => {});
  await field.fill('長い名前のプロジェクト Folder Alpha');
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: /^長い名前のプロジェクト Folder Alpha、/ }).first()).toBeVisible();

  // Library search finds the folder by name.
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }).first());
  await tapControl(screen, screen.getByTestId('collection.search.input')).catch(() => {});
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
  await expect(screen.getByTestId('folder.workspace.sections').last()).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await expect(screen.getByRole('button', { name: exactText(names[0]) })).toBeVisible();
  await expect(screen.getByRole('button', { name: exactText(names[1]) })).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());

  // Delete both root folders at once; the moved children move up to root.
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await tapControl(screen.getByRole('button', { name: exactText(names[2]) }).first());
  await tapControl(screen.getByRole('button', { name: exactText(names[3]) }).first());
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await expect(screen.getByRole('button', { name: exactText(names[2]) })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: exactText(names[0]) })).toBeVisible();
  await expect(screen.getByRole('button', { name: exactText(names[1]) })).toBeVisible();
  await expect(screen.getByText('0件を選択', { exact: true })).not.toBeVisible();
  await app.screenshot('folder-after-bulk-delete-light');
});

async function addScreenReviewSamples(screen: any) {
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen, screen.getByTestId('sidebar.settings'));
  const diagnostics = screen.getByTestId('settings.category.diagnostics');
  await scrollToControl(screen, diagnostics);
  await tapControl(screen, diagnostics);
  const add = screen.getByTestId('screenReview.samples.add');
  await scrollToControl(screen, add);
  await tapControl(screen, add);
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
}

test('subfolder row menu creates a child under the selected folder', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Nested-' + randomUUID().slice(0, 8);
  const parent = `Nested Parent ${marker}`;
  const child = `Nested Child ${marker}`;
  const grandchild = `Nested Grandchild ${marker}`;
  await createRootFolder(screen, parent);

  await tapControl(screen.getByRole('button', { name: exactText(parent) }).first());
  await expect(screen.getByTestId('folder.workspace.sections').last()).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'サブフォルダを作成', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(child);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByRole('button', { name: exactText(child) }).first()).toBeVisible();

  await tapControl(screen.getByLabel(`${child}の操作`).first());
  await tapControl(screen.getByRole('button', { name: 'サブフォルダを作成', exact: true }));
  await expect(screen.getByText(`「${child}」の中に作成します。あと2階層まで作成できます。`, { exact: true })).toBeVisible();
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(grandchild);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByRole('button', { name: exactText(child) }).first()).toBeVisible();

  await tapControl(screen.getByRole('button', { name: exactText(child) }).first());
  await expect(screen.getByTestId('folder.workspace.sections').last()).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await expect(screen.getByRole('button', { name: exactText(grandchild) }).first()).toBeVisible();
});

test('folder workspace scrolls its summary away while keeping the section menu pinned', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await addScreenReviewSamples(screen);
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  const folder = screen.getByRole('button', { name: /^画面確認（サンプル）、/ }).first();
  await expect(folder).toBeVisible();
  await tapControl(folder);

  const sections = screen.getByTestId('folder.workspace.sections');
  const summary = screen.getByText('議事録 16 · 成果物 2', { exact: true }).first();
  const rootTabs = /^root\.tab\./;
  await expect(sections).toBeVisible();
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await expect(summary).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await expect(screen.getByRole('button', { name: /^01 文字起こし前（サンプル）、/ })).toBeVisible();
  await expect(screen.getByTestId(rootTabs)).toHaveCount(4);
  const homeTab = screen.getByTestId('root.tab.home');
  const expandedTab = await homeTab.boundingBox();
  const expandedSummaryY = (await summary.boundingBox())?.y ?? 0;
  const summaryBox = async () => {
    if (await summary.count() === 0) return null;
    return await summary.boundingBox().catch(() => null);
  };
  const scrolledAway = async () => {
    const box = await summaryBox();
    return box === null || box.y < expandedSummaryY - 40;
  };
  await app.screenshot('folder-workspace-header-top');

  // Scrolling down scrolls the folder summary and knowledge line away while
  // the section menu stays pinned and usable above the list. This folder
  // scrolls far enough to settle the root footer collapsed, so the root tabs
  // leave the accessibility tree until the top is restored.
  await screen.swipe({ from: { x: 215, y: 700 }, to: { x: 215, y: 300 }, duration: 620 });
  await expect(sections).toBeVisible();
  await expect.poll(scrolledAway).toBe(true);
  // The long list scrolls far enough to collapse the root footer; the tabs
  // leave the accessibility tree while the section menu remains pinned.
  await expect(screen.getByTestId(rootTabs)).toHaveCount(0);
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
  await expect(screen.getByRole('button', { name: /^05 要約中（サンプル）、/ })).toBeVisible();
  await app.screenshot('folder-workspace-header-scrolled');

  // Scrolling back up restores the summary and the four root tabs.
  await screen.swipe({ from: { x: 215, y: 300 }, to: { x: 215, y: 740 }, duration: 620 });
  await expect.poll(async () => Math.abs(((await summaryBox())?.y ?? 9999) - expandedSummaryY)).toBeLessThan(20);
  await expect(screen.getByTestId(rootTabs)).toHaveCount(4);
  await expect.poll(async () => Math.abs(((await homeTab.boundingBox())?.y ?? 999) - (expandedTab?.y ?? 0))).toBeLessThan(4);

  // The pinned menu remains tappable while scrolled, and switching sections
  // returns to the top with the summary visible again.
  await screen.swipe({ from: { x: 215, y: 700 }, to: { x: 215, y: 300 }, duration: 620 });
  await expect(sections).toBeVisible();
  await expect.poll(scrolledAway).toBe(true);
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
  await expect(sections).toBeVisible();
  await expect.poll(async () => Math.abs(((await summaryBox())?.y ?? 9999) - expandedSummaryY)).toBeLessThan(20);
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  await expect(screen.getByRole('button', { name: 'ファイル', exact: true, selected: true })).toBeVisible();

  // Dark appearance keeps the same pinned section menu and readable rows.
  await device.setAppearance('dark');
  await screen.swipe({ from: { x: 215, y: 700 }, to: { x: 215, y: 300 }, duration: 620 });
  await expect(sections).toBeVisible();
  await expect.poll(scrolledAway).toBe(true);
  await app.screenshot('folder-workspace-header-scrolled-dark');
});

test('folder manual sort persists, keeps pins separate and hides reorder in auto modes', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const names = ['Manual Alpha', 'Manual Beta', 'Manual Gamma', 'Manual Delta'];
  for (const name of names) await createRootFolder(screen, name);

  await tapControl(options(screen));
  await expect(screen.getByRole('button', { name: '種類', exact: true })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '期間', exact: true })).toHaveCount(0);
  await tapControl(screen.getByRole('button', { name: '並び替え', exact: true }));
  await tapControl(screen.getByRole('button', { name: '手動', exact: true }));
  expect(await orderedFolders(screen, names)).toEqual(names);

  // Manual order reorders only inside its pinned or ordinary group.
  await openFolderMenu(screen, names[0]);
  await expect(screen.getByRole('button', { name: '上へ移動', exact: true })).toBeDisabled();
  await tapControl(screen.getByRole('button', { name: '下へ移動', exact: true }));
  expect(await orderedFolders(screen, names)).toEqual([names[1], names[0], names[2], names[3]]);

  await openFolderMenu(screen, names[3]);
  await tapControl(screen.getByRole('button', { name: 'ピン留め', exact: true }));
  expect(await orderedFolders(screen, names)).toEqual([names[3], names[1], names[0], names[2]]);
  await openFolderMenu(screen, names[3]);
  await expect(screen.getByRole('button', { name: '下へ移動', exact: true })).toBeDisabled();
  await screen.tapAt({ x: 20, y: 150 });
  await expect(screen.getByRole('button', { name: 'ピン留めを解除', exact: true })).toHaveCount(0);

  // Moving to an automatic sort hides manual reorder; the direction choice is
  // inside the sort submenu for the sorted fields.
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '並び替え', exact: true }));
  await tapControl(screen.getByRole('button', { name: '名前', exact: true }));
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '並び替え', exact: true }));
  await tapControl(screen.getByRole('button', { name: '昇順', exact: true }));
  expect(await orderedFolders(screen, names)).toEqual([names[3], names[0], names[1], names[2]]);
  await openFolderMenu(screen, names[0]);
  await expect(screen.getByRole('button', { name: '上へ移動', exact: true })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '下へ移動', exact: true })).toHaveCount(0);
  await screen.tapAt({ x: 20, y: 150 });

  // Returning to manual restores the stored order; manual mode has no direction rows.
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '並び替え', exact: true }));
  await tapControl(screen.getByRole('button', { name: '手動', exact: true }));
  expect(await orderedFolders(screen, names)).toEqual([names[3], names[1], names[0], names[2]]);
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '並び替え', exact: true }));
  await expect(screen.getByRole('button', { name: '昇順', exact: true })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '降順', exact: true })).toHaveCount(0);
  await screen.tapAt({ x: 20, y: 150 });

  await app.restart();
  await tapTab(screen, 'ライブラリ');
  expect(await orderedFolders(screen, names)).toEqual([names[3], names[1], names[0], names[2]]);
});

test('folder cards and menus omit monochrome covers', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const name = 'Text Only Folder ' + randomUUID().slice(0, 6);
  await createRootFolder(screen, name);

  await expect(screen.getByRole('button', { name: exactText(name) }).first()).toBeVisible();
  await openFolderMenu(screen, name);
  await expect(screen.getByRole('button', { name: '名前を変更', exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'カバーを変更', exact: true })).toHaveCount(0);
  await screen.tapAt({ x: 20, y: 150 });
  await expect(screen.getByTestId('library.options')).toBeVisible();

  await tapControl(screen.getByRole('button', { name: exactText(name) }).first());
  await expect(screen.getByTestId('folder.workspace.sections').last()).toBeVisible();
  await expect(screen.getByText('空のフォルダ', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await expect(screen.getByRole('button', { name: '名前を変更', exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'カバーを変更', exact: true })).toHaveCount(0);
  await screen.tapAt({ x: 20, y: 150 });
  await expect(screen.getByTestId('folder.workspace.sections').last()).toBeVisible();
});

test('folder batch delete leaves no partial change when storage rejects the transaction', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Rollback-' + randomUUID().slice(0, 8);
  const names = [`Rollback A ${marker}`, `Rollback B ${marker}`];
  for (const name of names) await createRootFolder(screen, name);

  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const readSpaces = () => sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';");
  const before = readSpaces();
  const trigger = 'reject_folder_' + randomUUID().replaceAll('-', '');
  // An empty folder deletion now writes only the folder document; reject that
  // participating write so the transaction rollback is what is exercised.
  sql(database, `CREATE TRIGGER ${trigger} BEFORE INSERT ON documents WHEN NEW.key='memoraSpaces' BEGIN SELECT RAISE(ABORT, 'isolated folder delete failure'); END;`);
  try {
    await tapControl(options(screen));
    await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
    for (const name of names) {
      await tapControl(screen.getByRole('button', { name: exactText(name) }).first());
    }
    await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();
    await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
    await expect(screen.getByText('フォルダを削除できませんでした', { exact: true })).toBeVisible();
    await expect(screen.getByText(/入れ子のフォルダは同時に移動できません/)).toHaveCount(0);
    await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
    expect(readSpaces()).toBe(before);
    for (const name of names) await expect(screen.getByRole('button', { name: exactText(name) }).first()).toBeVisible();
  } finally {
    sql(database, `DROP TRIGGER IF EXISTS ${trigger};`);
  }

  await app.restart();
  await tapTab(screen, 'ライブラリ');
  for (const name of names) await expect(screen.getByRole('button', { name: exactText(name) }).first()).toBeVisible();
});

test('folder review fixture renders dense, empty, pinned and long-name folders', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const existing = 'Keep Existing ' + randomUUID().slice(0, 6);
  await tapTab(screen, 'ライブラリ');
  await createRootFolder(screen, existing);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const diagnostics = screen.getByTestId('settings.category.diagnostics');
  await scrollToControl(screen, diagnostics);
  await tapControl(diagnostics);
  const add = screen.getByTestId('folderReview.samples.add');
  await scrollToControl(screen, add);
  await tapControl(add);
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();

  const pinned = screen.getByRole('button', { name: /^2026年度下期事業戦略および中期経営計画、.*ピン留め$/ }).first();
  await expect(pinned).toBeVisible();
  const boxes = await Promise.all([
    folderBox(screen, '事業戦略'), folderBox(screen, '2026年度下期事業戦略および中期経営計画')
  ]);
  expect(Math.abs(boxes[0].y - boxes[1].y)).toBeLessThan(4);
  expect(Math.abs(boxes[0].height - boxes[1].height)).toBeLessThan(4);
  await expect(screen.getByRole('button', { name: new RegExp('^' + existing + '、') }).first()).toBeVisible();
  await app.screenshot('folder-review-grid');
  const longAscii = screen.getByRole('button', { name: /^personal-notes-2026-Q4-weekly-review-archive-0123456789abcdef、空のフォルダ/ }).first();
  // The two-column grid gutter sits near x=215 on 440 pt; swipe inside the
  // right column so the gesture reaches the scroll view.
  for (let attempt = 0; attempt < 8 && !(await longAscii.isVisible().catch(() => false)); attempt++) {
    await screen.swipe({ from: { x: 300, y: 596 }, to: { x: 300, y: 240 }, duration: 500 });
  }
  await expect(longAscii).toBeVisible();
  // Swipe inside the grid's right column; a gesture on the column gutter can
  // be swallowed at 440 pt, while a card avoids the floating bottom controls.
  const archive = screen.getByRole('button', { name: /^アーカイブ、1件/ }).first();
  const composerBox = await screen.getByTestId('ai.composer.input').boundingBox();
  const fromY = composerBox ? Math.max(360, composerBox.y - 70) : 620;
  const toY = Math.max(160, fromY - 440);
  for (let attempt = 0; attempt < 6; attempt++) {
    if (await archive.isVisible().catch(() => false)) break;
    await screen.swipe({ from: { x: 300, y: fromY }, to: { x: 300, y: toY }, duration: 500 });
  }
  await expect(archive).toBeVisible();

  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: 'リスト表示', exact: true }));
  await app.screenshot('folder-review-list');
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: 'グリッド表示', exact: true }));

  // Subfolders remain reachable inside their parent workspace.
  const product = screen.getByRole('button', { name: /^プロダクト開発、/ }).first();
  await scrollToControl(screen, product, { minimumY: 160, maximumY: 760 });
  await tapControl(product);
  await expect(screen.getByTestId('folder.workspace.sections').last()).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await expect(screen.getByRole('button', { name: /^デザインレビュー、/ }).first()).toBeVisible();
  await expect(screen.getByTestId('folder.workspace.sections').last()).toBeVisible();
});

test('folder activity reflects descendant updates and meeting edits', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Activity-' + randomUUID().slice(0, 8);
  const parentName = `Activity Parent ${marker}`;
  const childName = `Activity Child ${marker}`;
  const meetingTitle = `Activity Meeting ${marker}`;
  await createRootFolder(screen, parentName);

  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const spaces = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
  const parent = spaces.find((space: any) => space.name === parentName);
  if (!parent) throw new Error('Missing activity parent folder');
  const childID = randomUUID();
  const meetingID = randomUUID();
  const swiftReference = (year: number, month: number, day: number) =>
    Date.UTC(year, month - 1, day) / 1000 - 978307200;
  const oldDate = swiftReference(2026, 1, 1);
  const activityDate = swiftReference(2026, 2, 15);
  parent.createdAt = oldDate;
  parent.updatedAt = oldDate;
  spaces.push({
    id: childID, name: childName, symbol: 'folder', parentFolderID: parent.id,
    sortOrder: 0, createdAt: oldDate, updatedAt: oldDate,
  });
  await device.closeApp();
  const bytes = Buffer.from(JSON.stringify(spaces)).toString('hex');
  sql(database, `UPDATE documents SET data=X'${bytes}' WHERE key='memoraSpaces';`);
  writeMeetings(database, [{
    id: meetingID, title: meetingTitle, createdAt: oldDate, updatedAt: activityDate,
    duration: 900, source: 'recording', status: { ready: {} }, summary: '',
    keyPoints: [], decisions: [], openQuestions: [], transcript: [], spaceID: childID,
  }]);
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');

  const escapedParent = parentName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const parentCard = () => screen.getByRole('button', { name: new RegExp('^' + escapedParent + '、') }).first();
  await expect(parentCard()).toBeVisible();
  await expect(parentCard()).toHaveAccessibleName(new RegExp('フォルダ 1.*2/15更新'));

  await tapControl(parentCard());
  await expect(screen.getByTestId('folder.workspace.sections').last()).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + childName + '、') }).first());
  await expect(screen.getByRole('button', { name: new RegExp('^' + childName + '、') }).first()).not.toBeVisible();
  await expect(screen.getByTestId('folder.workspace.sections').last()).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + meetingTitle + '、') }).first());
  await expect(screen.getByText(meetingTitle, { exact: true }).last()).toBeVisible();
  await expect(screen.getByRole('button', { name: 'その他', exact: true })).toBeVisible();
  await new Promise(resolve => setTimeout(resolve, 700));
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  // The meeting actions exceed a 393 pt screen height, so the native menu
  // scrolls inside its own sheet before rename is reachable.
  await screen.swipe({ from: { x: 300, y: 490 }, to: { x: 300, y: 220 }, duration: 400 });
  await tapControl(screen.getByRole('button', { name: '名前を変更', exact: true }));
  const titleField = screen.getByPlaceholder('会議名');
  await expect(titleField).toBeVisible();
  await tapControl(screen, titleField);
  await tapControl(screen, titleField).catch(() => {});
  await titleField.fill(meetingTitle + ' 更新');
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByText(meetingTitle + ' 更新', { exact: true }).last()).toBeVisible();
  // Record -> child folder -> parent folder -> Library root.
  await tapControl(screen.getByTestId('BackButton').first());
  await tapControl(screen.getByTestId('BackButton').first());
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();

  const now = new Date();
  const todayLabel = `${now.getMonth() + 1}/${now.getDate()}更新`;
  await expect(parentCard()).toBeVisible();
  await expect(parentCard()).toHaveAccessibleName(new RegExp(todayLabel.replace('/', '\\/')));
  await expect(parentCard()).not.toHaveAccessibleName(/2\/15更新/);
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
