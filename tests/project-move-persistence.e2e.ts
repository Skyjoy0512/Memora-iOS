import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { seedSummaryFixture } from './summary-fixture-helpers';
import { readMeetings, sql, writeMeetings } from './sqlite-fixture-helpers';
import { requireRootMenu, restartToLibrary, selectFolderSection, selectLibrarySection, tapControl, tapTab } from './ui-helpers';

test('bulk project move keeps the same records and survives a cold reopen', { timeout: 240_000 }, async ({ app, device, screen }) => {
  // This fixture creates a UUID-marked note in a dedicated fresh simulator, so
  // the store found below cannot be the preview or a real device database.
  const { database, fixture } = await seedSummaryFixture(app, device, screen);

  const sourceProject = { id: randomUUID(), name: '移動元プロジェクト', symbol: 'folder' };
  const destinationProject = { id: randomUUID(), name: '移動先プロジェクト', symbol: 'folder' };
  const firstTitle = '移動対象A 定例ミーティング';
  const secondTitle = '移動対象B 定例ミーティング';
  const unrelatedTitle = '移動対象外C 定例ミーティング';

  await device.closeApp();

  // Three records start in the source project. The newest two are the rows the
  // test will select; the oldest stays unrelated to the move.
  const records = [
    { ...fixture, id: randomUUID(), title: firstTitle, createdAt: fixture.createdAt + 120, spaceID: sourceProject.id },
    { ...fixture, id: randomUUID(), title: secondTitle, createdAt: fixture.createdAt + 60, spaceID: sourceProject.id },
    { ...fixture, id: randomUUID(), title: unrelatedTitle, createdAt: fixture.createdAt, spaceID: sourceProject.id },
  ];
  const [first, second, unrelated] = records;
  writeMeetings(database, records);
  const spaceValues = [
    ['memoraSpaces', [sourceProject, destinationProject]],
  ].map(([key, data]) => "('" + key + "',X'" + Buffer.from(JSON.stringify(data)).toString('hex') + "'," + fixture.createdAt + ')');
  sql(database, 'INSERT OR REPLACE INTO documents (key,data,updated_at) VALUES ' + spaceValues.join(','));

  // Swift writes UUIDs in upper case while the seed uses lower-case UUIDs.
  // Compare the same parsed identifiers without treating spelling as identity.
  const storedMembership = () => (readMeetings(database) ?? []).map((record: any) => ({
    id: String(record.id).toLowerCase(),
    spaceID: record.spaceID == null ? null : String(record.spaceID).toLowerCase(),
  }));
  expect(storedMembership()).toEqual(records.map((record) => ({ id: record.id, spaceID: sourceProject.id })));

  await restartToLibrary(app, screen);
  await selectLibrarySection(screen, 'ファイル');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + sourceProject.name + '、') }).first());
  await selectFolderSection(screen, 'ファイル');
  const firstRow = screen.getByRole('button', { name: new RegExp('^' + firstTitle + '、') });
  const secondRow = screen.getByRole('button', { name: new RegExp('^' + secondTitle + '、') });
  await expect(firstRow).toBeVisible();
  await expect(secondRow).toBeVisible();

  await firstRow.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible();
  await tapControl(secondRow);
  await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();

  await tapControl(screen.getByRole('button', { name: '移動', exact: true }));
  await expect(screen.getByText('移動先のフォルダ', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: destinationProject.name, exact: true }));
  await expect(screen.getByText('移動先のフォルダ', { exact: true })).not.toBeVisible();

  const movedMembership = [
    { id: first.id, spaceID: destinationProject.id },
    { id: second.id, spaceID: destinationProject.id },
    { id: unrelated.id, spaceID: sourceProject.id },
  ];
  await expect.poll(storedMembership).toEqual(movedMembership);

  const expectDestination = async () => {
    await selectLibrarySection(screen, 'プロジェクト');
    const back = screen.getByTestId('BackButton').first();
    if (await back.isVisible()) await tapControl(back);
    const destinationRow = screen.getByRole('button', { name: new RegExp('^' + destinationProject.name + '、') }).first();
    await tapControl(destinationRow);
    await expect(screen.getByRole('button', { name: new RegExp('^' + firstTitle + '、') })).toBeVisible();
    await expect(screen.getByRole('button', { name: new RegExp('^' + secondTitle + '、') })).toBeVisible();
    await expect(screen.getByRole('button', { name: new RegExp('^' + unrelatedTitle + '、') })).not.toBeVisible();
  };

  await expectDestination();

  // The durability assertion must read the stored rows before any readiness
  // helper touches the restarted UI. A cold launch can expose only a few nodes
  // before Library is ready, but the committed rows are already on disk.
  await app.restart();
  await expect(storedMembership()).toEqual(movedMembership);
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await expectDestination();
});
