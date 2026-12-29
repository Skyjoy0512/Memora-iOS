import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openFolderAddMenu, requireRootMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql, writeMeetings } from './sqlite-fixture-helpers';

test('folder chat suggestions deduplicate shared items, ignore unusable records and follow subfolder scope', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Scope-' + randomUUID().slice(0, 8);
  const parentName = `AI参照の親 ${marker}`;
  const childName = `AI参照の子 ${marker}`;
  const noteTitle = `共有メモ ${marker}`;
  const sharedBody = '親と子の両方から参照される資料の本文です。';

  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(parentName);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await selectFolderSection(screen, 'ファイル');

  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'サブフォルダを作成', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(childName);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByText(childName, { exact: true }).first()).toBeVisible();

  // Create a real saved note in the parent so the fixture starts from the
  // production source format, then add the child as a second reference.
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノートを書く', exact: true }));
  await tapControl(screen, screen.getByRole('textbox', { name: 'タイトル', exact: true })).catch(() => {});
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill(noteTitle);
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await body.tap({ position: { x: 12, y: 12 } });
  await body.pressSequentially(sharedBody);
  await expect(body).toHaveValue(sharedBody);
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + noteTitle + '、') }).first()).toBeVisible({ timeout: 60_000 });

  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const spaces = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
  const parent = spaces.find((space: any) => space.name === parentName);
  const child = spaces.find((space: any) => space.name === childName);
  if (!parent || !child || String(child.parentFolderID).toLowerCase() !== String(parent.id).toLowerCase()) {
    throw new Error('The parent and child folder were not saved');
  }
  await device.closeApp();

  const sources = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraProjectSources.v2';"));
  const note = sources.find((source: any) => source.title === noteTitle);
  if (!note) throw new Error('The saved note fixture is missing');
  note.projectID = parent.id;
  note.additionalProjectIDs = [child.id];
  const sourceHex = Buffer.from(JSON.stringify(sources), 'utf8').toString('hex');
  sql(database, `UPDATE documents SET data=X'${sourceHex}' WHERE key='memoraProjectSources.v2';`);

  const date = Date.now() / 1000 - 978307200;
  const usableChildMeeting = {
    id: randomUUID(), title: `子フォルダの議事録 ${marker}`, createdAt: date + 1, updatedAt: date + 1,
    duration: 600, source: 'recording', status: { ready: {} },
    summary: '子フォルダにだけある議事録の要約です。', keyPoints: [], decisions: [], openQuestions: [],
    transcript: [], spaceID: child.id,
  };
  const unusableParentMeeting = {
    id: randomUUID(), title: `本文未取得の議事録 ${marker}`, createdAt: date + 2, updatedAt: date + 2,
    duration: 120, source: 'recording', status: { waitingForTranscription: {} },
    summary: '', keyPoints: [], decisions: [], openQuestions: [],
    transcript: [], spaceID: parent.id,
  };
  writeMeetings(database, [usableChildMeeting, unusableParentMeeting]);

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + parentName + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await expect(screen.getByText('このフォルダとサブフォルダの中を見て答えます', { exact: true })).toBeVisible();

  // Shared note is one source (not two), the child record is one usable
  // meeting, and the empty waiting record adds no meeting suggestion.
  await expect(screen.getByTestId('folder.chat.suggestion.0')).toBeVisible();
  await expect(screen.getByText('この資料の要点をまとめて', { exact: true })).toBeVisible();
  await expect(screen.getByText('このフォルダの経緯をまとめて', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('folder.chat.suggestion.1')).toBeVisible();
  await expect(screen.getByTestId('folder.chat.suggestion.2')).toHaveCount(0);
  await expect(screen.getByText('資料の違いを比較して', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('前回の会議から変わった点は？', { exact: true })).toHaveCount(0);
  await app.screenshot('folder-chat-scope-with-subfolders');

  // Turning off subfolder references removes the child-only meeting while the
  // shared parent note remains, and the persisted setting matches the copy.
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  const toggle = screen.getByRole('button', { name: 'サブフォルダもAIで参照', exact: true });
  await expect(toggle).toBeVisible();
  await tapControl(toggle);
  await expect(screen.getByText('このフォルダの中だけを見て答えます', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('folder.chat.suggestion.0')).toBeVisible();
  await expect(screen.getByTestId('folder.chat.suggestion.1')).toHaveCount(0);
  await expect(screen.getByText('このフォルダの経緯をまとめて', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('この資料の要点をまとめて', { exact: true })).toBeVisible();
  await app.screenshot('folder-chat-scope-direct-only');

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + parentName + '、') }).first());
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await expect(screen.getByText('このフォルダの中だけを見て答えます', { exact: true })).toBeVisible();
  await expect(screen.getByText('このフォルダの経緯をまとめて', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('この資料の要点をまとめて', { exact: true })).toBeVisible();
});
