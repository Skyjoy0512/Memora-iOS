import { randomUUID } from 'node:crypto';
import { existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openFolderAddMenu, requireRootMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, readMeetings, sql, writeMeetings } from './sqlite-fixture-helpers';

const options = (screen: any) => screen.getByTestId('library.options');
const storedId = (value: any) => String(value).toLowerCase();

test('deleting parent and child folders preserves real files, detaches chats, drops rules and rolls back on failure', { timeout: 360_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'DelIntegrity-' + randomUUID().slice(0, 8);
  const parentName = `削除対象の親 ${marker}`;
  const childName = `削除対象の子 ${marker}`;
  const grandchildName = `残る孫 ${marker}`;
  const otherName = `残る別フォルダ ${marker}`;
  const noteTitle = `保持する資料 ${marker}`;
  const meetingTitle = `保持する議事録 ${marker}`;
  const documentTitle = `保持する成果物 ${marker}`;
  const chatTitle = `保持するチャット ${marker}`;
  const noteBody = 'Deleting folders keeps this note body and its original file.';
  const documentBody = 'Deleting folders keeps this document markdown.';

  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(parentName);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await selectFolderSection(screen, 'ファイル');

  // Create a production note in the parent so its real text file and reference
  // travel through the deletion unchanged.
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノートを書く', exact: true }));
  await tapControl(screen, screen.getByRole('textbox', { name: 'タイトル', exact: true })).catch(() => {});
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill(noteTitle);
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await body.tap({ position: { x: 12, y: 12 } });
  await body.pressSequentially(noteBody);
  await expect(body).toHaveValue(noteBody);
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + noteTitle + '、') }).first()).toBeVisible({ timeout: 60_000 });

  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const spaces = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
  const parent = spaces.find((space: any) => space.name === parentName);
  if (!parent) throw new Error('The deletion parent folder was not saved');
  const date = Date.now() / 1000 - 978307200;
  const child = {
    id: randomUUID(), name: childName, symbol: 'folder', parentFolderID: parent.id,
    sortOrder: 0, isFavorite: true, createdAt: date, updatedAt: date,
  };
  const grandchild = {
    id: randomUUID(), name: grandchildName, symbol: 'folder', parentFolderID: child.id,
    sortOrder: 0, createdAt: date, updatedAt: date,
  };
  const other = {
    id: randomUUID(), name: otherName, symbol: 'folder', sortOrder: 1,
    createdAt: date, updatedAt: date,
  };
  await device.closeApp();
  spaces.push(child, grandchild, other);
  sql(database, `UPDATE documents SET data=X'${Buffer.from(JSON.stringify(spaces), 'utf8').toString('hex')}' WHERE key='memoraSpaces';`);

  const readSources = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraProjectSources.v2';"));
  const readDocuments = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraDocuments';"));
  const readChats = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraProjectChats.v2';"));
  const readRules = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraAutoFilingRules.v1';"));

  const sources = readSources();
  const note = sources.find((source: any) => source.title === noteTitle);
  if (!note || !note.extractedTextReference) throw new Error('The saved note fixture is missing its text file');
  const noteFile = join(dirname(database), 'WorkspaceFiles', note.extractedTextReference);
  expect(existsSync(noteFile)).toBe(true);
  note.projectID = child.id;
  note.additionalProjectIDs = [other.id];
  const sourceHex = Buffer.from(JSON.stringify(sources), 'utf8').toString('hex');
  sql(database, `UPDATE documents SET data=X'${sourceHex}' WHERE key='memoraProjectSources.v2';`);

  const meetingID = randomUUID();
  const documentID = randomUUID();
  const chatID = randomUUID();
  const chatMessageID = randomUUID();
  const ruleID = randomUUID();
  const meeting = {
    id: meetingID, title: meetingTitle, createdAt: date + 1, updatedAt: date + 1,
    duration: 600, source: 'recording', status: { ready: {} },
    summary: '削除後も保持する議事録の要約です。', keyPoints: [], decisions: [], openQuestions: [],
    transcript: [], spaceID: child.id,
    additionalSpaceIDs: [grandchild.id, other.id], libraryVisibility: 'visible',
  };
  const document = {
    id: documentID, title: documentTitle, kind: 'document', markdown: documentBody, slides: [],
    spaceID: grandchild.id, additionalSpaceIDs: [child.id, other.id],
    libraryVisibility: 'projectOnly', createdAt: date + 2, updatedAt: date + 2,
  };
  const chat = {
    id: chatID, projectID: child.id, title: chatTitle, createdAt: date + 3, updatedAt: date + 3,
    messages: [{ id: chatMessageID, role: 'user', text: '保持する質問', createdAt: date + 3, citations: [] }],
    pendingMessageID: chatMessageID,
  };
  const rule = {
    id: ruleID, folderID: child.id, seriesKey: 'fixture-series-' + marker,
    title: '削除対象の定例', isEnabled: true, createdAt: date + 4,
  };
  writeMeetings(database, [meeting]);
  const seedValues: [string, any][] = [
    ['memoraDocuments', [document]],
    ['memoraProjectChats.v2', [chat]],
    ['memoraAutoFilingRules.v1', [rule]],
  ];
  sql(database, 'BEGIN IMMEDIATE; ' + seedValues.map(([key, value]) =>
    `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('${key}',X'${Buffer.from(JSON.stringify(value), 'utf8').toString('hex')}',${date});`).join(' ') + ' COMMIT;');

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  const parentCard = () => screen.getByRole('button', { name: new RegExp('^' + parentName + '、') }).first();
  const childCard = () => screen.getByRole('button', { name: new RegExp('^' + childName + '、') }).first();
  await expect(parentCard()).toBeVisible();
  await expect(childCard()).toBeVisible();

  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await tapControl(parentCard());
  await tapControl(childCard());
  await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();

  const snapshot = () => JSON.stringify({
    spaces: sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"),
    sources: sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraProjectSources.v2';"),
    documents: sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraDocuments';"),
    chats: sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraProjectChats.v2';"),
    rules: sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraAutoFilingRules.v1';"),
    meetings: readMeetings(database),
  });
  const beforeFailure = snapshot();
  const trigger = 'reject_folder_delete_' + randomUUID().replaceAll('-', '');
  sql(database, `CREATE TRIGGER ${trigger} BEFORE INSERT ON documents WHEN NEW.key='memoraProjectChats.v2' BEGIN SELECT RAISE(ABORT, 'isolated folder deletion failure'); END;`);
  try {
    await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
    await expect(screen.getByText('フォルダを削除できませんでした', { exact: true })).toBeVisible();
    await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
    await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();
    expect(snapshot()).toBe(beforeFailure);
  } finally {
    sql(database, `DROP TRIGGER IF EXISTS ${trigger};`);
  }

  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await expect(screen.getByText('2件を選択', { exact: true })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '元に戻す', exact: true })).toBeVisible();
  await expect.poll(() => {
    const spacesAfter = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
    const ids = spacesAfter.map((space: any) => storedId(space.id));
    return {
      parentGone: !ids.includes(storedId(parent.id)),
      childGone: !ids.includes(storedId(child.id)),
      grandchildRoot: spacesAfter.find((space: any) => storedId(space.id) === storedId(grandchild.id))?.parentFolderID ?? null,
      otherKept: ids.includes(storedId(other.id)),
    };
  }).toEqual({
    parentGone: true, childGone: true, grandchildRoot: null, otherKept: true,
  });

  // The meeting and document also belonged to the surviving grandchild, so
  // deleting the child reference promotes that surviving folder and keeps the
  // other root reference; the source had only the child and the other folder.
  const storedMeeting = (readMeetings(database) ?? []).find((item: any) => storedId(item.id) === meetingID);
  expect(storedId(storedMeeting.spaceID)).toBe(storedId(grandchild.id));
  expect((storedMeeting.additionalSpaceIDs ?? []).map(storedId)).toEqual([storedId(other.id)]);
  expect(storedMeeting.summary).toBe('削除後も保持する議事録の要約です。');
  const storedDocument = readDocuments().find((item: any) => storedId(item.id) === documentID);
  expect(storedId(storedDocument.spaceID)).toBe(storedId(grandchild.id));
  expect((storedDocument.additionalSpaceIDs ?? []).map(storedId)).toEqual([storedId(other.id)]);
  expect(storedDocument.markdown).toBe(documentBody);
  const storedSource = readSources().find((item: any) => item.title === noteTitle);
  expect(storedId(storedSource.projectID)).toBe(storedId(other.id));
  expect(storedSource.additionalProjectIDs ?? null).toBe(null);
  expect(storedSource.extractedTextReference).toBe(note.extractedTextReference);
  expect(existsSync(noteFile)).toBe(true);
  const storedChat = readChats().find((item: any) => storedId(item.id) === chatID);
  expect(storedChat.projectID ?? null).toBe(null);
  expect(storedChat.pendingMessageID ?? null).toBe(null);
  expect(storedChat.lastFailure).toContain('フォルダを削除したため');
  expect(storedChat.messages[0].text).toBe('保持する質問');
  expect(readRules().some((item: any) => storedId(item.id) === ruleID)).toBe(false);

  const beforeRestart = snapshot();
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  const beforeParsed = JSON.parse(beforeRestart);
  const afterParsed = JSON.parse(snapshot());
  expect({ ...afterParsed, spaces: null }).toEqual({ ...beforeParsed, spaces: null });
  const beforeSpaces = JSON.parse(beforeParsed.spaces);
  const afterSpaces = JSON.parse(afterParsed.spaces);
  const stripTone = (space: any) => { const { tone, ...rest } = space; return rest; };
  expect(afterSpaces.map(stripTone)).toEqual(beforeSpaces.map(stripTone));
  expect(afterSpaces.filter((space: any) => !space.parentFolderID)
    .every((space: any) => typeof space.tone === 'string')).toBe(true);
  await expect(screen.getByRole('button', { name: new RegExp('^' + grandchildName + '、') }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: new RegExp('^' + otherName + '、') }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: new RegExp('^' + parentName + '、') })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: new RegExp('^' + childName + '、') })).toHaveCount(0);
});
