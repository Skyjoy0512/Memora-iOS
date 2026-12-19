import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { seedSummaryFixture } from './summary-fixture-helpers';
import { readMeetings, sql, writeMeetings } from './sqlite-fixture-helpers';
import { restartToLibrary, tapControl } from './ui-helpers';

const rowPrefix = 'memora.meeting.';
const newestTitle = '検証用アーカイブ・最新の記録';
const targetTitle = '検証用アーカイブ・中央の記録';
const oldestTitle = '検証用アーカイブ・最古の記録';

function appleTimestamp(iso: string) {
  return Date.parse(iso) / 1000 - 978307200;
}

function rowKey(id: string) {
  return rowPrefix + id.toLowerCase();
}

function titlePrefix(title: string) {
  return new RegExp('^' + title.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'));
}

function fixtureRecord(id: string, title: string, createdAt: string, transcript: string) {
  return {
    id,
    title,
    createdAt: appleTimestamp(createdAt),
    duration: 120,
    source: 'importFile',
    status: { ready: {} },
    summary: `${title}の要約。`,
    keyPoints: [`${title}の要点`],
    decisions: [`${title}の決定`],
    openQuestions: [`${title}の未解決事項`],
    transcript: [{
      id: randomUUID(), speaker: '話者1', speakerIsCertain: true, timestamp: 0, text: transcript,
      identificationStatus: 'manual',
    }],
    notes: `${title}のメモ`,
    participantIDs: [randomUUID()],
    calendarEventID: `archive-undo-${id}`,
    privacy: {
      classification: 'general',
      allowsCloudAI: false,
      allowsAutomaticAgentAccess: false,
      allowsAutomaticWebhook: false,
      allowsTeamSharing: false,
      updatedAt: appleTimestamp('2025-02-20T00:00:00Z'),
    },
  };
}

function recordIDs(records: any[]) {
  return records.map(record => String(record.id).toLowerCase());
}

// One direct SQLite read keeps the short window between deletion and Undo for
// the action itself. The rows are looked up by their canonical lower-case keys.
function rowHexes(database: string, ids: string[]) {
  const keys = ids.map(id => `'${rowKey(id)}'`).join(', ');
  const rows = sql(database,
    `SELECT key || ' ' || hex(data) FROM documents WHERE key IN (${keys});`);
  const hexes: Record<string, string> = {};
  for (const line of rows.split('\n')) {
    if (!line) continue;
    const space = line.indexOf(' ');
    hexes[line.slice(0, space)] = line.slice(space + 1);
  }
  return hexes;
}

const uuidPattern = /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi;

function normalized(value: any): any {
  if (typeof value === 'string') return value.replace(uuidPattern, match => match.toLowerCase());
  if (Array.isArray(value)) return value.map(normalized);
  if (value && typeof value === 'object') {
    const result: Record<string, any> = {};
    for (const key of Object.keys(value)) result[key] = normalized(value[key]);
    return result;
  }
  return value;
}

// Undo re-encodes the restored row, which uppercases stored UUIDs. The fixture
// explicitly seeds the defaults Meeting always encodes (notes, privacy and the
// transcript's identification status), so the complete payload object is
// compared here rather than only an id, title or subset of fields.
function expectPayloadRestored(actual: any, expected: any) {
  expect(normalized(actual)).toEqual(normalized(expected));
}

async function openAllLibraryFiles(screen: any) {
  await tapControl(screen.getByRole('button', { name: /^すべてのファイル、/ }));
}

test('Library delete and Undo restore the exact archive payload and order across relaunch', { timeout: 300_000 }, async ({ app, device, screen }) => {
  const { database } = await seedSummaryFixture(app, device, screen);
  await device.closeApp();

  // Seed in display order; the target is the center record and holds optional
  // UUID and text fields so the restore has to preserve more than an id.
  const records = [
    fixtureRecord(randomUUID(), newestTitle, '2025-03-03T01:00:00Z', '最新の記録の発話内容です。'),
    fixtureRecord(randomUUID(), targetTitle, '2025-03-02T01:00:00Z', '中央の記録の発話内容です。'),
    fixtureRecord(randomUUID(), oldestTitle, '2025-03-01T01:00:00Z', '最古の記録の発話内容です。'),
  ];
  writeMeetings(database, records);
  const expectedOrder = recordIDs(records);

  await restartToLibrary(app, screen);
  // Library is a folder browser; open the cross-folder file list explicitly.
  await openAllLibraryFiles(screen);
  const targetRow = screen.getByRole('button', { name: titlePrefix(targetTitle) }).first();
  await expect(targetRow).toBeVisible({ timeout: 15_000 });

  const durable = readMeetings(database);
  if (!durable) throw new Error('The seeded meeting archive is missing');
  expect(durable).toHaveLength(3);
  expect(recordIDs(durable)).toEqual(expectedOrder);
  const target = durable[1];
  expect(String(target.title)).toBe(targetTitle);
  const targetID = expectedOrder[1];
  const peerIDs = [expectedOrder[0], expectedOrder[2]];
  const rowsBefore = rowHexes(database, expectedOrder);
  expect(rowsBefore[rowKey(targetID)]).toBeTruthy();
  for (const id of peerIDs) expect(rowsBefore[rowKey(id)]).toBeTruthy();

  await targetRow.longPress({ duration: 800 });
  const remove = screen.getByRole('button', { name: '削除', exact: true }).last();
  await expect(remove).toBeVisible();
  await tapControl(remove);

  // The toast owns the five-second window; read the durable rows once, then
  // take the live offer rather than adding timed waits in between.
  const undo = screen.getByRole('button', { name: '取り消す', exact: true });
  await expect(undo).toBeVisible({ timeout: 3_000 });

  const afterDelete = readMeetings(database);
  if (!afterDelete) throw new Error('The meeting archive disappeared after the deletion');
  expect(afterDelete).toHaveLength(2);
  expect(recordIDs(afterDelete)).toEqual(peerIDs);
  expect(recordIDs(afterDelete)).not.toContain(targetID);
  expect(afterDelete[0]).toEqual(durable[0]);
  expect(afterDelete[1]).toEqual(durable[2]);
  const rowsAfterDelete = rowHexes(database, expectedOrder);
  expect(rowsAfterDelete[rowKey(targetID)]).toBeUndefined();
  for (const id of peerIDs) expect(rowsAfterDelete[rowKey(id)]).toBe(rowsBefore[rowKey(id)]);

  await tapControl(undo);
  await expect(undo).not.toBeVisible();
  await expect(targetRow).toBeVisible({ timeout: 10_000 });

  const afterUndo = readMeetings(database);
  if (!afterUndo) throw new Error('The meeting archive disappeared after Undo');
  expect(afterUndo).toHaveLength(3);
  expect(recordIDs(afterUndo)).toEqual(expectedOrder);
  expectPayloadRestored(afterUndo[1], target);
  const rowsAfterUndo = rowHexes(database, expectedOrder);
  expect(rowsAfterUndo[rowKey(targetID)]).toBeTruthy();
  for (const id of peerIDs) expect(rowsAfterUndo[rowKey(id)]).toBe(rowsBefore[rowKey(id)]);
  await expect(targetRow.getByText(targetTitle, { exact: true })).toBeVisible();

  // A relaunch reads the archive without seeding it again, so only the restored
  // rows can produce the target record and its visible title.
  await restartToLibrary(app, screen);
  const afterRelaunch = readMeetings(database);
  if (!afterRelaunch) throw new Error('The restored meeting archive is unreadable after relaunch');
  expect(afterRelaunch).toHaveLength(3);
  expect(recordIDs(afterRelaunch)).toEqual(expectedOrder);
  expectPayloadRestored(afterRelaunch[1], target);

  await openAllLibraryFiles(screen);
  const relaunchedRow = screen.getByRole('button', { name: titlePrefix(targetTitle) }).first();
  await expect(relaunchedRow).toBeVisible({ timeout: 15_000 });
  await expect(relaunchedRow.getByText(targetTitle, { exact: true })).toBeVisible();
});
