import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql, writeMeetings } from './sqlite-fixture-helpers';

const longTitle = '表示検証：定例ミーティングの決済サイクル変更・集計基準の統一・接客対応と次回リリースの確認事項';
const secondTitle = 'レビュー定例：画面確認用の二番目の議事録';
const thirdTitle = 'レビュー対象外：三番目の議事録';

async function createFolderAndSeed(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  const folderName = 'E2E-Layout-' + randomUUID().slice(0, 8);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(folderName);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();

  const identity = await device.foregroundApp();
  const database = isolatedDatabase(folderName, identity.bundleId!, 'memoraSpaces');
  const spaces = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
  const folder = spaces.find((space: any) => space.name === folderName);
  if (!folder) throw new Error('The layout folder was not saved');

  await device.closeApp();
  const base = Date.now() / 1000 - 978307200;
  writeMeetings(database, [longTitle, secondTitle, thirdTitle].map((title, index) => ({
    id: randomUUID(), title, createdAt: base + 180 - index * 60, duration: 1800,
    source: 'recording', status: { ready: {} }, summary: `${title} の要約です。`,
    keyPoints: [], decisions: [], openQuestions: [], transcript: [], spaceID: folder.id,
  })));
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + folderName + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  return { folderName, database, folder };
}

async function rowFor(screen: any, title: string) {
  const row = screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first();
  await expect(row).toBeVisible();
  return row;
}

async function layoutSnapshot(screen: any, title: string) {
  const row = await rowFor(screen, title);
  const titleText = row.getByText(title, { exact: true });
  const metadata = row.getByText(/ · 30分$/).first();
  const box = await row.boundingBox();
  const titleBox = await titleText.boundingBox();
  const metadataBox = await metadata.boundingBox();
  if (!box || !titleBox || !metadataBox) throw new Error('Record row content has no frame');
  return { row, box, titleBox, metadataBox };
}

function expectLayoutInside(box: any, titleBox: any, metadataBox: any) {
  expect(titleBox.x).toBeGreaterThanOrEqual(box.x);
  expect(titleBox.x + titleBox.width).toBeLessThanOrEqual(box.x + box.width + 1);
  expect(metadataBox.x).toBeCloseTo(titleBox.x, 0);
  expect(titleBox.y + titleBox.height).toBeLessThanOrEqual(metadataBox.y);
  expect(metadataBox.y + metadataBox.height).toBeLessThanOrEqual(box.y + box.height + 1);
  expect(titleBox.height).toBeGreaterThan(30);
}

test('Folder selection keeps wrapped text inside its rows through mode changes', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await createFolderAndSeed(app, device, screen);
  const before = await layoutSnapshot(screen, longTitle);
  expectLayoutInside(before.box, before.titleBox, before.metadataBox);
  await app.screenshot('library-preview-before-selection');

  const row = await rowFor(screen, longTitle);
  await row.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible();
  await expect(row).toBeSelected();
  const selected = await layoutSnapshot(screen, longTitle);
  // The selection check mark takes trailing width, so the wrapped title may
  // grow while every line must still stay inside its row.
  expect(selected.box.height).toBeGreaterThanOrEqual(before.box.height - 1);
  expect(selected.titleBox.width).toBeLessThanOrEqual(before.titleBox.width + 1);
  expectLayoutInside(selected.box, selected.titleBox, selected.metadataBox);
  await app.screenshot('library-preview-selected');

  const second = await rowFor(screen, secondTitle);
  await tapControl(second);
  await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();
  await expect(row).toBeSelected();
  await expect(second).toBeSelected();
  const selectedAgain = await layoutSnapshot(screen, longTitle);
  expectLayoutInside(selectedAgain.box, selectedAgain.titleBox, selectedAgain.metadataBox);

  await tapControl(screen.getByRole('button', { name: '検索', exact: true }).first());
  await expect(screen.getByTestId('collection.search.input')).toBeDisabled();
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByText('2件を選択', { exact: true })).not.toBeVisible();
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByTestId('collection.search.input')).not.toBeVisible();
  await expect(row).not.toBeSelected();
  const restored = await layoutSnapshot(screen, longTitle);
  expect(restored.box.y).toBeCloseTo(before.box.y, 0);
  expect(restored.box.height).toBeCloseTo(before.box.height, 0);
  expectLayoutInside(restored.box, restored.titleBox, restored.metadataBox);
});

test('Folder search preserves results through selection, cancel and clearing the query', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await createFolderAndSeed(app, device, screen);
  const first = await rowFor(screen, longTitle);
  const second = await rowFor(screen, secondTitle);
  const other = await rowFor(screen, thirdTitle);
  expect(first).toBeVisible();

  await tapControl(screen.getByRole('button', { name: '検索', exact: true }).first());
  const query = screen.getByTestId('collection.search.input');
  await tapControl(screen, query).catch(() => {});
  await query.fill('定例');
  await expect(query).toHaveValue('定例');
  await expect(await rowFor(screen, longTitle)).toBeVisible();
  await expect(await rowFor(screen, secondTitle)).toBeVisible();
  await expect(screen.getByRole('button', { name: new RegExp('^' + thirdTitle + '、') })).not.toBeVisible();

  const searchRow = await rowFor(screen, longTitle);
  await searchRow.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible();
  await expect(query).toBeDisabled();
  await expect(query).toHaveValue('定例');
  await expect(searchRow).toBeSelected();

  await tapControl(await rowFor(screen, secondTitle));
  await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();
  await expect(await rowFor(screen, secondTitle)).toBeSelected();
  await app.screenshot('library-search-selection');

  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(query).toBeEnabled();
  await expect(query).toHaveValue('定例');
  await expect(await rowFor(screen, longTitle)).toBeVisible();
  await expect(await rowFor(screen, secondTitle)).toBeVisible();
  await expect(screen.getByRole('button', { name: new RegExp('^' + thirdTitle + '、') })).not.toBeVisible();

  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByTestId('collection.search.input')).not.toBeVisible();
  await expect(await rowFor(screen, thirdTitle)).toBeVisible();
});
