import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql, writeMeetings } from './sqlite-fixture-helpers';

function escaped(value: string) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

// One production store: grid/list switch warms the folder caches, then a
// move, a rename, an unfile and a delete from an active search must refresh
// counts, order, unfiled totals and folder-chat candidates without a restart.
test('folder and list caches refresh after move, rename, unfile and delete', { timeout: 360_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Cache-' + randomUUID().slice(0, 8);
  const parentName = `キャッシュ親 ${marker}`;
  const childName = `キャッシュ子 ${marker}`;
  const otherName = `キャッシュ別 ${marker}`;
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(parentName);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  await device.closeApp();

  const base = Date.now() / 1000 - 978307200;
  const parent = { id: randomUUID(), name: parentName, symbol: 'folder', sortOrder: 0,
    includesSubfoldersInAI: true, createdAt: base - 7200, updatedAt: base - 7200 };
  const child = { id: randomUUID(), name: childName, symbol: 'folder', parentFolderID: parent.id,
    sortOrder: 0, includesSubfoldersInAI: true, createdAt: base - 7100, updatedAt: base - 7100 };
  const other = { id: randomUUID(), name: otherName, symbol: 'folder', sortOrder: 1,
    includesSubfoldersInAI: true, createdAt: base - 7000, updatedAt: base - 7000 };
  const titleA = `キャッシュ会議A ${marker}`;
  const titleB = `キャッシュ会議B ${marker}`;
  const otherTitle = `別フォルダ会議 ${marker}`;
  const makeMeeting = (title: string, createdAt: number, spaceID: string) => ({
    id: randomUUID(), title, createdAt, updatedAt: createdAt, duration: 1800,
    source: 'recording', status: { ready: {} }, summary: `${title} の要約です。`,
    keyPoints: [], decisions: [], openQuestions: [], transcript: [], spaceID,
  });
  const meetingA = makeMeeting(titleA, base - 120, parent.id);
  const meetingB = makeMeeting(titleB, base - 600, parent.id);
  const otherMeeting = makeMeeting(otherTitle, base - 1000, other.id);
  const task = { id: randomUUID(), title: `期限タスク ${marker}`, meetingID: meetingA.id,
    isCompleted: false, dueDate: base - 86400, assignee: '担当', remindsAtDue: false };
  writeMeetings(database, [meetingA, meetingB, otherMeeting]);
  sql(database, 'BEGIN IMMEDIATE; ' + [
    ['memoraSpaces', [parent, child, other]],
    ['memoraTasks', [task]],
  ].map(([key, value]) => `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('${key}',X'${Buffer.from(JSON.stringify(value)).toString('hex')}',0);`).join(' ') + ' COMMIT;');

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  const parentCard = () => screen.getByRole('button', { name: new RegExp('^' + escaped(parentName) + '(?:、|$)') }).first();
  await expect(parentCard()).toBeVisible();

  // Grid → list → grid hits the folder-summary cache on the same screen.
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: 'リスト表示', exact: true }));
  await expect(parentCard()).toBeVisible();
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: 'グリッド表示', exact: true }));
  await expect(parentCard()).toBeVisible();

  await tapControl(parentCard());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await expect(screen.getByText('期限を過ぎているタスクを確認して', { exact: true })).toBeVisible();
  await expect(screen.getByText('前回の会議から変わった点は？', { exact: true })).toBeVisible();

  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  const rowA = () => screen.getByRole('button', { name: new RegExp('^' + escaped(titleA) + '、') }).first();
  const rowB = () => screen.getByRole('button', { name: new RegExp('^' + escaped(titleB) + '、') }).first();
  await expect(rowA()).toBeVisible();
  await expect(rowB()).toBeVisible();
  const boxA = await rowA().boundingBox();
  const boxB = await rowB().boundingBox();
  if (!boxA || !boxB) throw new Error('Missing rows for order check');
  expect(boxA.y).toBeLessThan(boxB.y);

  // Rename B inside its detail. The folder row must update in place.
  await tapControl(rowB());
  await expect(screen.getByRole('button', { name: 'その他', exact: true })).toBeVisible();
  await new Promise(resolve => { setTimeout(resolve, 500); });
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  // The detail actions exceed the screen height; scroll them like a person.
  await screen.swipe({ from: { x: 300, y: 560 }, to: { x: 300, y: 260 }, duration: 500 });
  const rename = screen.getByRole('button', { name: '名前を変更', exact: true });
  await expect(rename).toBeVisible();
  await tapControl(rename);
  const titleField = screen.getByPlaceholder('会議名');
  await expect(titleField).toBeVisible();
  const updatedTitle = `${titleB} 更新`;
  await tapControl(screen, titleField);
  await tapControl(screen, titleField).catch(() => {});
  await titleField.fill(updatedTitle);
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByText(updatedTitle, { exact: true }).last()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  const updatedRowB = () => screen.getByRole('button', { name: new RegExp('^' + escaped(updatedTitle) + '、') }).first();
  await expect(updatedRowB()).toBeVisible();

  // Move A out to 未分類; counts and folder-chat candidates refresh.
  await rowA().longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: 'フォルダへ移動', exact: true }));
  const unfiledChoice = screen.getByRole('button', { name: '未分類', exact: true });
  await expect(unfiledChoice).toBeVisible();
  await tapControl(unfiledChoice);
  await expect(screen.getByText('移動先', { exact: true })).not.toBeVisible();
  await expect(rowA()).toHaveCount(0);
  await expect(updatedRowB()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await expect(screen.getByText('期限を過ぎているタスクを確認して', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('前回の会議から変わった点は？', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('このフォルダの経緯をまとめて', { exact: true })).toBeVisible();

  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await expect(screen.getByRole('button', { name: new RegExp('^' + escaped(parentName) + '、議事録 1') }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: new RegExp('^' + escaped(otherName) + '、議事録 1') }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: /^未分類、1件/ }).first()).toBeVisible();

  // Unfile B; the parent count drops and 未分類 gains the row.
  await tapControl(parentCard());
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  await updatedRowB().longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: 'フォルダから外す', exact: true }));
  await expect(updatedRowB()).toHaveCount(0);
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByRole('button', { name: /^未分類、2件/ }).first()).toBeVisible();

  // Delete the unfiled row from an active Library search; search and counts
  // must reflect the deletion without a relaunch.
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }).first());
  const input = screen.getByTestId('collection.search.input');
  await tapControl(screen, input);
  await tapControl(screen, input).catch(() => {});
  await input.fill(updatedTitle);
  const resultRow = () => screen.getByRole('button', { name: new RegExp('^' + escaped(updatedTitle) + '、') }).first();
  await expect(resultRow()).toBeVisible();
  await device.dismissKeyboard();
  await resultRow().longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }).last());
  await expect(resultRow()).toHaveCount(0);
  await expect(screen.getByText('見つかりませんでした', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByRole('button', { name: /^未分類、1件/ }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: /^未分類、2件/ })).toHaveCount(0);
});
