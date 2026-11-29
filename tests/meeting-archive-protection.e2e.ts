import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { seedSummaryFixture } from './summary-fixture-helpers';
import { sql } from './sqlite-fixture-helpers';
import { tapControl } from './ui-helpers';

// These scenarios damage only the archive of the UI-created fixture database
// that seedSummaryFixture isolates by its own UUID marker. The exact row key
// comes from the fixture id, so a mutation cannot touch another record.
const archiveManifestKey = 'memora.meetings.archive.v1';
const protectedAlertTitle = '保存データを読み込めませんでした';
const protectedAlertMessage = '保存データを読み込めませんでした。データを壊さないため、この起動では保存を停止しています。アプリを再起動してください。';
const createControlName = '追加メニュー';
const malformedManifestHex = '01FF';

function rowHex(database: string, key: string) {
  return sql(database, `SELECT hex(data) FROM documents WHERE key='${key}';`);
}

function seededRow(database: string, id: string) {
  const key = `memora.meeting.${id.toLowerCase()}`;
  const hex = rowHex(database, key);
  if (!hex) throw new Error('The seeded meeting row is missing');
  return { key, hex };
}

function manifestHex(database: string) {
  return sql(database, `SELECT hex(data) FROM documents WHERE key='${archiveManifestKey}';`);
}

async function restartIntoProtectedState(app: any, screen: any, database: string,
  rowKey: string, expectedRowHex: string, expectedManifestHex: string) {
  await app.restart();
  await expect(screen.getByText(protectedAlertTitle, { exact: true }).last()).toBeVisible({ timeout: 60_000 });
  await expect(screen.getByText(protectedAlertMessage, { exact: true })).toBeVisible();
  expect(rowHex(database, rowKey)).toBe(expectedRowHex);
  expect(manifestHex(database)).toBe(expectedManifestHex);
}

async function dismissAlertAndAssertWritesUnavailable(screen: any) {
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  const create = screen.getByRole('button', { name: createControlName, exact: true }).first();
  await expect(create).toBeVisible();
  await expect(create).toBeDisabled();
}

test('a malformed meeting archive manifest protects the surviving row across launches', { timeout: 300_000 }, async ({ app, device, screen }) => {
  const { database, fixture } = await seedSummaryFixture(app, device, screen);
  await device.closeApp();
  const { key: rowKey, hex: rowHexBeforeDamage } = seededRow(database, fixture.id);

  // Only this fixture's manifest changes, and only while its own row is present.
  const changed = sql(database, `UPDATE documents SET data=X'${malformedManifestHex}' WHERE key='${archiveManifestKey}' AND EXISTS (SELECT 1 FROM documents WHERE key='${rowKey}'); SELECT changes();`);
  expect(changed).toBe('1');
  expect(manifestHex(database)).toBe(malformedManifestHex);
  expect(rowHex(database, rowKey)).toBe(rowHexBeforeDamage);

  await restartIntoProtectedState(app, screen, database, rowKey, rowHexBeforeDamage, malformedManifestHex);
  await dismissAlertAndAssertWritesUnavailable(screen);

  await restartIntoProtectedState(app, screen, database, rowKey, rowHexBeforeDamage, malformedManifestHex);
});

test('a missing meeting archive manifest protects the surviving row across launches', { timeout: 300_000 }, async ({ app, device, screen }) => {
  const { database, fixture } = await seedSummaryFixture(app, device, screen);
  await device.closeApp();
  const { key: rowKey, hex: rowHexBeforeDamage } = seededRow(database, fixture.id);

  // The manifest is removed; the row it described is left untouched.
  const deleted = sql(database, `DELETE FROM documents WHERE key='${archiveManifestKey}' AND EXISTS (SELECT 1 FROM documents WHERE key='${rowKey}'); SELECT changes();`);
  expect(deleted).toBe('1');
  expect(manifestHex(database)).toBe('');
  expect(rowHex(database, rowKey)).toBe(rowHexBeforeDamage);

  await restartIntoProtectedState(app, screen, database, rowKey, rowHexBeforeDamage, '');
  await dismissAlertAndAssertWritesUnavailable(screen);

  await restartIntoProtectedState(app, screen, database, rowKey, rowHexBeforeDamage, '');
});
