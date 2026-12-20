import { randomUUID } from 'node:crypto';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { seedSummaryFixture } from './summary-fixture-helpers';
import { readMeetings, sql } from './sqlite-fixture-helpers';
import { tapControl, tapTab, scrollToControl, replaceEditorWithPaste } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('summary sample is additive, recoverable and displays its image without a tap', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { database, fixture } = await seedSummaryFixture(app, device, screen);
  const records = () => {
    const stored = readMeetings(database);
    if (!stored) throw new Error('The seeded record archive could not be read.');
    return stored;
  };
  const sampleID = '77777777-7777-7777-7777-777777777777';
  const title = '発売準備ミーティング（サンプル）';
  async function settings() {
    await tapControl(screen.getByRole('button', { name: /^(Back|戻る|前に戻る|ライブラリ|ホーム)$/ }).first());
    await tapControl(screen.getByLabel('メニュー').first());
    await tapControl(screen.getByTestId('sidebar.settings'));
    const diagnostics = screen.getByTestId('settings.category.diagnostics');
    await scrollToControl(screen, diagnostics);
    await tapControl(diagnostics);
    await scrollToControl(screen, screen.getByTestId('summary.sample.open'));
  }
  await settings();
  const original = records();
  if (original.length !== 1 || original[0].id.toLowerCase() !== fixture.id.toLowerCase()) {
    throw new Error('The seeded archive did not contain exactly its one original record.');
  }
  expect(original[0]).toEqual(fixture);
  const trigger = 'sample_failure_' + randomUUID().replaceAll('-', '');
  let installed = false;
  const inject = () => {
    // A sample addition writes the new record row and the order manifest in the
    // same transaction as the other sample documents.
    sql(database, `CREATE TRIGGER ${trigger} BEFORE INSERT ON documents WHEN NEW.key LIKE 'memora.meeting.%' OR NEW.key='memora.meetings.archive.v1' BEGIN SELECT RAISE(ABORT, 'isolated sample save failure'); END;`);
    installed = true;
  };
  const recover = () => {
    if (installed) { sql(database, `DROP TRIGGER ${trigger};`); installed = false; }
  };
  try {
    inject();
    await tapControl(screen.getByTestId('summary.sample.open'));
    await expect(screen.getByTestId('summary.sample.failure')).toBeVisible();
    expect(records()).toEqual(original);
    await expect(screen.getByTestId('summary.sample.open')).toBeVisible();
  } finally { recover(); }
  await tapControl(screen.getByTestId('summary.sample.open'));
  // During the native push, Library and detail can both expose this title.
  await expect(screen.getByText(title, { exact: true, visible: true }).last()).toBeVisible();
  await expect(screen.getByText(/初回の設定を録音後へ移す/).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノート', exact: true }));
  await expect(screen.getByText(/表示確認用の架空データ。/).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '要約', exact: true }));
  await app.screenshot('inline-summary-sample-light');
  expect(records()).toHaveLength(2);
  expect(records().find((record: any) => record.id.toLowerCase() === fixture.id.toLowerCase())).toEqual(fixture);
  let sample = records().find((record: any) => record.id.toLowerCase() === sampleID);
  expect(sample.audioURL).toBeUndefined();
  expect(sample.summary).toContain('  - 理由：');
  const reason = screen.getByRole('button', { name: '理由：初回テストでは、設定項目の多さが録音開始を妨げていた。', exact: true });
  await scrollToControl(screen, reason);
  await expect(reason).toBeVisible();
  await app.screenshot('summary-branch-hierarchy-light');
  await device.setAppearance('dark');
  await app.screenshot('summary-branch-hierarchy-dark');
  const editedReason = '理由：検証前のため、効果はまだ確定していない。';
  await tapControl(reason);
  await replaceEditorWithPaste(screen, device, screen.getByRole('textbox', { name: '本文', exact: true }), editedReason);
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }));
  await expect.poll(() => records().find((record: any) => record.id.toLowerCase() === sampleID).summary.includes('  - ' + editedReason)).toBe(true);
  sample = records().find((record: any) => record.id.toLowerCase() === sampleID);
  await settings();
  await tapControl(screen.getByTestId('summary.sample.open'));
  await expect(screen.getByText(/理由：検証前のため、効果はまだ確定していない。/).first()).toBeVisible();
  expect(records()).toHaveLength(2);
  expect(records().find((record: any) => record.id.toLowerCase() === sampleID)).toEqual(sample);
  await app.screenshot('inline-summary-sample-dark');
  await app.restart();
  expect(records()).toHaveLength(2);
  expect(records().find((record: any) => record.id.toLowerCase() === sampleID)).toEqual(sample);
  await tapControl(screen.getByRole('button', { name: 'サンプルを削除', exact: true }));
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await expect.poll(() => records().length).toBe(1);
  expect(records()[0].id.toLowerCase()).toBe(fixture.id.toLowerCase());
  expect(records()[0].summary).toBe(fixture.summary);
});
