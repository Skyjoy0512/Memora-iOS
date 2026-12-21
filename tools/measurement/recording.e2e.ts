import { randomUUID } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, tapControl, tapTab } from '../../tests/ui-helpers';
import { isolatedDatabase, readMeetings, sql } from '../../tests/sqlite-fixture-helpers';

async function sleep(ms: number) { await new Promise(resolve => setTimeout(resolve, ms)); }

function performanceEntries(database: string): any[] {
  const raw = sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraPerformanceLog';");
  return raw ? JSON.parse(raw) : [];
}

test('measurement: recording save to transcription start', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const marker = 'PerfRecord-' + randomUUID().slice(0, 8);
  await device.openLink('memora://new-memo');
  const confirmOpen = screen.getByRole('button', { name: '開く', exact: true });
  await expect.poll(async () => await screen.getByRole('textbox', { name: 'タイトル', exact: true }).isVisible() || await confirmOpen.isVisible()).toBe(true);
  if (await confirmOpen.isVisible()) await tapControl(confirmOpen);
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill(marker);
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await body.tap({ position: { x: 12, y: 12 } });
  await body.pressSequentially('recording timing fixture');
  const closeKeyboard = screen.getByRole('button', { name: 'キーボードを閉じる', exact: true });
  if (await closeKeyboard.isVisible()) await tapControl(closeKeyboard);
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: '保存', exact: true })).not.toBeVisible({ timeout: 30_000 });
  await sleep(600);
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraProjectSources.v2');
  const plus = screen.getByRole('button', { name: '追加メニュー', exact: true }).first();
  const plusFrame = await plus.boundingBox();
  await device.setPermission('microphone', 'grant');
  await app.restart();
  await requireRootMenu(app, screen);
  await sleep(700);
  const since = Date.now() / 1000 - 978307200;
  if (!plusFrame) throw new Error('Missing capture plus');
  await screen.tapAt({ x: plusFrame.x + plusFrame.width / 2, y: plusFrame.y + plusFrame.height / 2 });
  await expect(screen.getByRole('button', { name: '録音する', exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '録音する', exact: true }));
  await expect(screen.getByRole('button', { name: '一時停止', exact: true })).toBeVisible();
  await sleep(1600);
  if (await screen.getByTestId('recording.details').isVisible()) {
    await tapControl(screen.getByTestId('recording.details'));
  }
  const finish = screen.getByRole('button', { name: '完了', exact: true });
  await expect(finish).toBeVisible({ timeout: 10_000 });
  const stopAt = performance.now();
  await tapControl(finish);
  await expect.poll(async () => (readMeetings(database) ?? []).length >= 1, { timeout: 30_000 }).toBe(true);
  await sleep(1800);
  const meetings = readMeetings(database) ?? [];
  const record = meetings[meetings.length - 1];
  const entries = performanceEntries(database).filter(entry => entry.recordedAt >= since);
  const output = {
    marker,
    stopCommandMs: performance.now() - stopAt,
    recordStatus: record.status,
    entries: entries.filter(entry => /録音|文字起こし|進捗/.test(entry.name)),
  };
  const file = process.env.MEMORA_PERF_OUTPUT
    ? join(process.env.MEMORA_PERF_OUTPUT, `recording-${process.env.MEMORA_PERF_TAG ?? 'run'}.json`)
    : join(process.cwd(), '.e2e', 'recording.json');
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, JSON.stringify(output, null, 2));
  console.log('PERF_RECORDING=' + file);
  console.log('RECORDING_RESULT=' + JSON.stringify(output));
});
