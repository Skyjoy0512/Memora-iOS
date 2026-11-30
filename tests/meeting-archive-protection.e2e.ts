import { randomUUID } from 'node:crypto';
import { existsSync, readFileSync, readdirSync, realpathSync } from 'node:fs';
import { dirname, join, resolve, sep } from 'node:path';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { seedSummaryFixture } from './summary-fixture-helpers';
import { sql, writeMeetings } from './sqlite-fixture-helpers';
import { scrollToControl, tapControl } from './ui-helpers';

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

function backupPackageNames(folder: string) {
  return readdirSync(folder, { withFileTypes: true })
    .filter(entry => entry.isDirectory() && existsSync(join(folder, entry.name, 'manifest.json')))
    .map(entry => entry.name)
    .sort();
}

async function openBackupRecovery(screen: any) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  const data = screen.getByTestId('settings.category.data').first();
  await scrollToControl(screen, data);
  await tapControl(screen, data);
  const backup = screen.getByText('バックアップ', { exact: true }).first();
  await scrollToControl(screen, backup);
  await tapControl(screen, backup);
  const recover = screen.getByTestId('backup.archive.recover').first();
  await scrollToControl(screen, recover);
  await expect(recover).toBeVisible();
  return recover;
}

test('readable records recover to a separate backup while the damaged archive stays untouched', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { database, fixture } = await seedSummaryFixture(app, device, screen);
  await device.closeApp();

  const healthy = JSON.parse(JSON.stringify(fixture));
  const damaged = { ...healthy, id: randomUUID(), title: `${healthy.title}・破損` };
  writeMeetings(database, [healthy, damaged]);

  const healthyRow = seededRow(database, healthy.id);
  const damagedRow = seededRow(database, damaged.id);
  const manifestBeforeDamage = manifestHex(database);
  const manifest = JSON.parse(Buffer.from(manifestBeforeDamage, 'hex').toString('utf8'));
  expect(manifest.schemaVersion).toBe(1);
  expect(manifest.ids.map((id: string) => id.toLowerCase()))
    .toEqual([healthy.id.toLowerCase(), damaged.id.toLowerCase()]);

  // Only the second row's digest changes; its payload still decodes, so a
  // recovery that skips digest verification would wrongly include it.
  const corruptedRowHex = (damagedRow.hex.startsWith('00') ? '01' : '00') + damagedRow.hex.slice(2);
  const damagedOnly = sql(database,
    `UPDATE documents SET data=X'${corruptedRowHex}' WHERE key='${damagedRow.key}' AND EXISTS (SELECT 1 FROM documents WHERE key='${healthyRow.key}'); SELECT changes();`);
  expect(damagedOnly).toBe('1');
  const damagedHex = rowHex(database, damagedRow.key);
  expect(damagedHex).not.toBe(damagedRow.hex);
  expect(rowHex(database, healthyRow.key)).toBe(healthyRow.hex);
  expect(manifestHex(database)).toBe(manifestBeforeDamage);

  await restartIntoProtectedState(app, screen, database, damagedRow.key, damagedHex, manifestBeforeDamage);
  expect(rowHex(database, healthyRow.key)).toBe(healthyRow.hex);
  await dismissAlertAndAssertWritesUnavailable(screen);

  const container = realpathSync(resolve(dirname(database), '../../..'));
  const temporaryFolder = realpathSync(join(container, 'tmp'));
  expect(temporaryFolder.startsWith(container + sep)).toBe(true);
  const existingPackages = new Set(backupPackageNames(temporaryFolder));

  const recover = await openBackupRecovery(screen);
  await tapControl(recover);
  // The package is offered through the standard share sheet. Waiting for its
  // close control first keeps a package that might be withdrawn on failure
  // from racing the folder proof below.
  await expect(screen.getByRole('button', { name: /^(Close|閉じる)$/, visible: true }).first())
    .toBeVisible({ timeout: 60_000 });

  const freshPackages = () => backupPackageNames(temporaryFolder)
    .filter(name => !existingPackages.has(name));
  let recoveredPackage = '';
  await expect.poll(() => {
    const fresh = freshPackages();
    recoveredPackage = fresh.length === 1 ? fresh[0] : '';
    return fresh.length;
  }, { timeout: 120_000 }).toBe(1);
  if (!recoveredPackage) throw new Error('The recovery package was not written');

  // Read the new package from the isolated container; no external share
  // destination is chosen and the system share sheet is only captured.
  await app.screenshot('meeting-archive-recovery-share');
  const recovered = JSON.parse(readFileSync(join(temporaryFolder, recoveredPackage, 'manifest.json'), 'utf8'));
  expect(recovered.meetings).toHaveLength(1);
  expect(recovered.meetings[0].id.toLowerCase()).toBe(healthy.id.toLowerCase());
  expect(recovered.meetings[0].title).toBe(healthy.title);
  expect(recovered.meetings[0].summary).toBe(healthy.summary);
  expect(recovered.meetings.some((meeting: any) => meeting.id.toLowerCase() === damaged.id.toLowerCase())).toBe(false);

  // The recovery only reads the protected archive: every original byte stays put.
  expect(rowHex(database, healthyRow.key)).toBe(healthyRow.hex);
  expect(rowHex(database, damagedRow.key)).toBe(damagedHex);
  expect(manifestHex(database)).toBe(manifestBeforeDamage);
});
