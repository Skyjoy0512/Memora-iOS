import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql, writeMeetings } from './sqlite-fixture-helpers';

// Debug-only URL probe calls the production transient progress update while
// Home is mounted; the persisted number-only log must show no meeting re-sort
// or ID-index rebuild during the 20 ticks.
test('transient progress ticks keep the Home order and ID index caches', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'ProgressCache-' + randomUUID().slice(0, 8);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  await device.closeApp();

  const base = Date.now() / 1000 - 978307200;
  const meeting = {
    id: randomUUID(), title: `進捗キャッシュ会議 ${marker}`, createdAt: base - 60, updatedAt: base - 60,
    duration: 600, source: 'recording', status: { ready: {} }, summary: '要約',
    keyPoints: [], decisions: [], openQuestions: [], transcript: [],
  };
  writeMeetings(database, [meeting]);
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');
  await expect(screen.getByRole('button', { name: new RegExp('^' + meeting.title) }).first()).toBeVisible();
  await new Promise(resolve => { setTimeout(resolve, 1_500); });
  const before = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraPerformanceLog';") || '[]');
  const startCount = before.filter((entry: any) => entry.name === '一覧（議事録並べ替え）').length;
  const indexStart = before.filter((entry: any) => entry.name === '一覧（会議ID索引生成）').length;

  async function runProbe(expectedProbeCount: number) {
    await device.openLink('memora://debug-progress');
    await expect.poll(async () => {
      const raw = sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraPerformanceLog';");
      const entries = raw ? JSON.parse(raw) : [];
      return entries.filter((entry: any) => entry.name === '進捗プローブ').length >= expectedProbeCount;
    }, { timeout: 20_000 }).toBe(true);
    await new Promise(resolve => { setTimeout(resolve, 300); });
    return JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraPerformanceLog';") || '[]');
  }
  const after = await runProbe(1);
  const probes = after.filter((entry: any) => entry.name === '進捗プローブ');
  expect(probes[0]?.count).toBe(20);
  expect(after.filter((entry: any) => entry.name === '一覧（議事録並べ替え）').length).toBe(startCount);
  // The first probe call warms a cold lazy ID index once; the warm cache must
  // not be rebuilt by any of the 20 ticks (or the whole second probe run).
  const indexAfterFirst = after.filter((entry: any) => entry.name === '一覧（会議ID索引生成）').length;
  expect(indexAfterFirst - indexStart).toBeLessThanOrEqual(1);
  const afterSecond = await runProbe(2);
  expect(afterSecond.filter((entry: any) => entry.name === '進捗プローブ').length).toBe(2);
  expect(afterSecond.filter((entry: any) => entry.name === '一覧（議事録並べ替え）').length).toBe(startCount);
  expect(afterSecond.filter((entry: any) => entry.name === '一覧（会議ID索引生成）').length).toBe(indexAfterFirst);
  await expect(screen.getByRole('button', { name: new RegExp('^' + meeting.title) }).first()).toBeVisible();
});
