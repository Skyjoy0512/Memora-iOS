import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openFolderAddMenu, requireRootMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, readMeetings, sql, writeMeetings } from './sqlite-fixture-helpers';

const options = (screen: any) => screen.getByTestId('library.options');

async function createRootFolder(screen: any, name: string) {
  await tapControl(options(screen));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(options(screen)).toBeVisible();
}

async function openFolder(screen: any, name: string) {
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + name + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
}

async function selectMixedTriple(screen: any, meetingTitle: string, noteTitle: string, documentTitle: string) {
  const meetingRow = screen.getByRole('button', { name: new RegExp('^' + meetingTitle + '、') }).first();
  const noteRow = screen.getByRole('button', { name: new RegExp('^' + noteTitle + '、') }).first();
  await expect(meetingRow).toBeVisible();
  await expect(noteRow).toBeVisible();
  await meetingRow.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible();
  await tapControl(noteRow);
  await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }));
  const documentRow = screen.getByRole('button', { name: new RegExp('^' + documentTitle + '、') }).first();
  await expect(documentRow).toBeVisible();
  await tapControl(documentRow);
  await expect(screen.getByText('3件を選択', { exact: true }).first()).toBeVisible();
}

test('mixed folder bulk move and unlink keep one reference each and roll back on storage failure', { timeout: 360_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Mixed-' + randomUUID().slice(0, 8);
  const sourceName = `一括元 ${marker}`;
  const destinationName = `一括先 ${marker}`;
  const noteTitle = `一括対象メモ ${marker}`;
  const meetingTitle = `一括対象議事録 ${marker}`;
  const documentTitle = `一括対象成果物 ${marker}`;
  const noteBody = 'Bulk filing keeps this note body and its original file.';
  const documentBody = 'Bulk filing keeps this document markdown.';

  await createRootFolder(screen, sourceName);
  await createRootFolder(screen, destinationName);
  await openFolder(screen, sourceName);

  // Use a production-created note so every stored field and file reference is
  // real before adding a second folder reference and mixed peers.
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
  const sourceFolder = spaces.find((space: any) => space.name === sourceName);
  const destinationFolder = spaces.find((space: any) => space.name === destinationName);
  if (!sourceFolder || !destinationFolder) throw new Error('Filing folders were not saved');
  const sourceID = String(sourceFolder.id).toLowerCase();
  const destinationID = String(destinationFolder.id).toLowerCase();

  const readSources = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraProjectSources.v2';"));
  const readDocuments = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraDocuments';"));
  const storedId = (value: any) => String(value).toLowerCase();

  await device.closeApp();
  const sources = readSources();
  const note = sources.find((source: any) => source.title === noteTitle);
  if (!note) throw new Error('The saved note fixture is missing');
  note.projectID = sourceFolder.id;
  note.additionalProjectIDs = [destinationFolder.id];
  sql(database, `UPDATE documents SET data=X'${Buffer.from(JSON.stringify(sources), 'utf8').toString('hex')}' WHERE key='memoraProjectSources.v2';`);
  const noteTextReference = note.extractedTextReference;
  expect(noteTextReference).toBeTruthy();

  const date = Date.now() / 1000 - 978307200;
  const meetingID = randomUUID();
  const documentID = randomUUID();
  const meeting = {
    id: meetingID, title: meetingTitle, createdAt: date + 1, updatedAt: date + 1,
    duration: 600, source: 'recording', status: { ready: {} },
    summary: '混在一括操作の議事録です。', keyPoints: [], decisions: [], openQuestions: [],
    transcript: [], spaceID: sourceFolder.id, additionalSpaceIDs: [destinationFolder.id],
    libraryVisibility: 'visible',
  };
  const document = {
    id: documentID, title: documentTitle, kind: 'document', markdown: documentBody, slides: [],
    spaceID: sourceFolder.id, additionalSpaceIDs: [destinationFolder.id], libraryVisibility: 'visible',
    createdAt: date + 2, updatedAt: date + 2,
  };
  writeMeetings(database, [meeting]);
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraDocuments',X'${Buffer.from(JSON.stringify([document])).toString('hex')}',${date + 2});`);

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await openFolder(screen, sourceName);
  await selectMixedTriple(screen, meetingTitle, noteTitle, documentTitle);

  // A move replaces every folder reference with the chosen destination only.
  await tapControl(screen.getByRole('button', { name: '移動', exact: true }));
  await expect(screen.getByText('移動先のフォルダ', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: destinationName, exact: true }).last());
  await expect(screen.getByText('移動先のフォルダ', { exact: true })).not.toBeVisible();
  await expect.poll(() => {
    const storedMeeting = (readMeetings(database) ?? []).find((item: any) => storedId(item.id) === meetingID);
    const storedDocument = readDocuments().find((item: any) => storedId(item.id) === documentID);
    const storedSource = readSources().find((item: any) => item.title === noteTitle);
    return {
      meetingSpace: storedId(storedMeeting?.spaceID),
      meetingAdditional: storedMeeting?.additionalSpaceIDs ?? null,
      documentSpace: storedId(storedDocument?.spaceID),
      documentAdditional: storedDocument?.additionalSpaceIDs ?? null,
      sourceSpace: storedId(storedSource?.projectID),
      sourceAdditional: storedSource?.additionalProjectIDs ?? null,
    };
  }).toEqual({
    meetingSpace: destinationID, meetingAdditional: null,
    documentSpace: destinationID, documentAdditional: null,
    sourceSpace: destinationID, sourceAdditional: null,
  });
  const movedSource = readSources().find((item: any) => item.title === noteTitle);
  const movedDocument = readDocuments().find((item: any) => storedId(item.id) === documentID);
  expect(movedSource.extractedTextReference).toBe(noteTextReference);
  expect(movedDocument.markdown).toBe(documentBody);

  // Add a second reference back to the original folder, then remove only that
  // reference in one mixed selection. The destination stays canonical.
  await device.closeApp();
  const movedMeeting = (readMeetings(database) ?? []).find((item: any) => storedId(item.id) === meetingID);
  movedMeeting.additionalSpaceIDs = [sourceFolder.id];
  writeMeetings(database, [movedMeeting]);
  const linkedSources = readSources();
  linkedSources.find((item: any) => item.title === noteTitle).additionalProjectIDs = [sourceFolder.id];
  sql(database, `UPDATE documents SET data=X'${Buffer.from(JSON.stringify(linkedSources), 'utf8').toString('hex')}' WHERE key='memoraProjectSources.v2';`);
  const linkedDocuments = readDocuments();
  linkedDocuments.find((item: any) => storedId(item.id) === documentID).additionalSpaceIDs = [sourceFolder.id];
  sql(database, `UPDATE documents SET data=X'${Buffer.from(JSON.stringify(linkedDocuments), 'utf8').toString('hex')}' WHERE key='memoraDocuments';`);

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await openFolder(screen, sourceName);
  await selectMixedTriple(screen, meetingTitle, noteTitle, documentTitle);
  await tapControl(screen.getByRole('button', { name: 'フォルダから外す', exact: true }));
  await expect(screen.getByText('外すフォルダ', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: sourceName, exact: true }).last());
  await expect(screen.getByText('外すフォルダ', { exact: true })).not.toBeVisible();
  await expect.poll(() => {
    const storedMeeting = (readMeetings(database) ?? []).find((item: any) => storedId(item.id) === meetingID);
    const storedDocument = readDocuments().find((item: any) => storedId(item.id) === documentID);
    const storedSource = readSources().find((item: any) => item.title === noteTitle);
    return {
      meetingSpace: storedId(storedMeeting?.spaceID),
      meetingAdditional: storedMeeting?.additionalSpaceIDs ?? null,
      documentSpace: storedId(storedDocument?.spaceID),
      documentAdditional: storedDocument?.additionalSpaceIDs ?? null,
      sourceSpace: storedId(storedSource?.projectID),
      sourceAdditional: storedSource?.additionalProjectIDs ?? null,
    };
  }).toEqual({
    meetingSpace: destinationID, meetingAdditional: null,
    documentSpace: destinationID, documentAdditional: null,
    sourceSpace: destinationID, sourceAdditional: null,
  });
  expect(readSources().find((item: any) => item.title === noteTitle).extractedTextReference).toBe(noteTextReference);
  expect(readDocuments().find((item: any) => storedId(item.id) === documentID).markdown).toBe(documentBody);

  // Attempt a mixed move from the destination while SQLite rejects one key in
  // the batch: the alert appears, selection stays, and every collection and
  // archive row is byte-for-byte unchanged before and after a cold restart.
  await device.closeApp();
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await openFolder(screen, destinationName);
  await selectMixedTriple(screen, meetingTitle, noteTitle, documentTitle);
  const snapshot = () => JSON.stringify({
    spaces: sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"),
    sources: sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraProjectSources.v2';"),
    documents: sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraDocuments';"),
    meetings: readMeetings(database),
  });
  const beforeFailure = snapshot();
  const trigger = 'reject_bulk_' + randomUUID().replaceAll('-', '');
  sql(database, `CREATE TRIGGER ${trigger} BEFORE INSERT ON documents WHEN NEW.key='memoraProjectSources.v2' BEGIN SELECT RAISE(ABORT, 'isolated bulk move failure'); END;`);
  try {
    await tapControl(screen.getByRole('button', { name: '移動', exact: true }));
    await expect(screen.getByText('移動先のフォルダ', { exact: true })).toBeVisible();
    await tapControl(screen.getByRole('button', { name: sourceName, exact: true }).last());
    await expect(screen.getByText('一括操作を完了できませんでした', { exact: true })).toBeVisible();
    await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
    await expect(screen.getByText('3件を選択', { exact: true }).first()).toBeVisible();
    expect(snapshot()).toBe(beforeFailure);
  } finally {
    sql(database, `DROP TRIGGER IF EXISTS ${trigger};`);
  }

  await app.restart();
  await requireRootMenu(app, screen);
  expect(snapshot()).toBe(beforeFailure);
  await tapTab(screen, 'ライブラリ');
  await openFolder(screen, destinationName);
  await expect(screen.getByRole('button', { name: new RegExp('^' + meetingTitle + '、') }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: new RegExp('^' + noteTitle + '、') }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + documentTitle + '、') }).first()).toBeVisible();
});
