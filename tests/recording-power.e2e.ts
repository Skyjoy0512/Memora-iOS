import { randomUUID } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdtempSync, rmSync, rmdirSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, primeNotificationPermission, requireRootMenu, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, readMeetings, readRecordingDraft, sql } from './sqlite-fixture-helpers';

test('power mode changes and pause preserve the AAC recording and SQLite draft', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen, { microphone: 'grant' });
  await primeNotificationPermission(app, device, screen);
  const marker = 'recording-power-' + randomUUID();
  const plus = screen.getByRole('button', { name: '追加メニュー', exact: true }).first();
  const plusFrame = await plus.boundingBox();
  if (!plusFrame) throw new Error('Missing capture plus frame before note creation');
  await tapControl(plus);
  await tapControl(screen.getByRole('button', { name: 'ノートと資料を追加', exact: true }));
  await tapControl(screen, screen.getByRole('textbox', { name: 'タイトル', exact: true })).catch(() => {});
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill(marker);
  const noteBody = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await tapControl(screen, noteBody);
  await noteBody.pressSequentially('recording power ' + marker);
  for (const label of ['キーボードを閉じる', '完了']) {
    const control = screen.getByRole('button', { name: label, exact: true }).first();
    if (await control.isVisible()) { await tapControl(control); break; }
  }
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByText('ジャーナルに足す', { exact: true })).not.toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraProjectSources.v2');
  await app.restart();
  await requireRootMenu(app, screen);
  // After relaunch the e2e accessibility bridge can report the layered floating
  // plus as a full-screen rect; reuse its verified frame and tap that point.
  await new Promise<void>(resolve => { setTimeout(resolve, 500); });
  await screen.tapAt({ x: plusFrame.x + plusFrame.width / 2, y: plusFrame.y + plusFrame.height / 2 });
  await expect(screen.getByRole('button', { name: '録音する', exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '録音する', exact: true }));
  await expect(screen.getByRole('button', { name: '一時停止', exact: true })).toBeVisible();
  const draft = () => readRecordingDraft(database);
  const firstDraft = draft();
  expect(firstDraft?.fileName).toMatch(/\.m4a$/);
  const root = dirname(dirname(dirname(dirname(database))));
  const audio = join(root, 'Documents', 'Recordings', firstDraft.fileName.split('/').pop());
  expect(existsSync(audio)).toBe(true);
  await app.screenshot('recording-compact');

  // The compact card holds pause/終了して保存; swipe to the large detent for the
  // recording options and detail sections.
  await screen.swipe({ from: { x: 220, y: 600 }, to: { x: 220, y: 200 }, duration: 500 });
  await expect(screen.getByTestId('recording.options')).toBeVisible();
  await expect(screen.getByTestId('recording.details')).toBeVisible();
  await tapControl(screen.getByTestId('recording.details'));
  const title = screen.getByTestId('recording.title');
  await expect(title).toBeVisible();
  const recordingTitle = 'Recording ' + marker;
  await tapControl(screen, title);
  await expect(title).toBeFocused();
  await tapControl(screen, title).catch(() => {});
  await title.fill(recordingTitle);
  await expect(title).toHaveValue(recordingTitle);
  await expect(screen.getByRole('textbox', { name: '録音中のメモ' })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }));
  await expect(title).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: '重要マーク', exact: true }));
  await expect(screen.getByText('重要マークはありません', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノート', exact: true }));
  await expect(title).toHaveValue(recordingTitle);
  await app.screenshot('recording-details');

  await tapControl(screen.getByTestId('recording.options'));
  await tapControl(screen.getByText('省電力', { exact: true }));
  await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }));
  await expect(screen.getByText('省電力動作中です。音声は同じ品質で録音し、保存後に文字起こしします。', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノート', exact: true }));

  await tapControl(screen.getByTestId('recording.details'));
  await expect(screen.getByRole('button', { name: '一時停止', exact: true })).toBeVisible();
  expect(draft().fileName).toBe(firstDraft.fileName);
  await tapControl(screen.getByRole('button', { name: '一時停止', exact: true }));
  await expect(screen.getByRole('button', { name: '再開', exact: true })).toBeVisible();
  expect(draft().fileName).toBe(firstDraft.fileName);
  await tapControl(screen.getByRole('button', { name: '再開', exact: true }));
  await expect(screen.getByRole('button', { name: '一時停止', exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '録音画面を閉じる', exact: true }));
  await expect(screen.getByRole('button', { name: /録音を続けています/ }).first()).toBeVisible();
  expect(draft().fileName).toBe(firstDraft.fileName);
  await tapTab(screen, 'ライブラリ');
  expect(draft().fileName).toBe(firstDraft.fileName);
  await tapTab(screen, 'Ask AI');
  expect(draft().fileName).toBe(firstDraft.fileName);
  await tapTab(screen, 'ホーム');
  expect(draft().fileName).toBe(firstDraft.fileName);
  await tapControl(screen.getByRole('button', { name: /録音を続けています/ }).first());
  await expect(screen.getByRole('button', { name: '終了して保存', exact: true })).toBeVisible();
  await app.screenshot('recording-low-power-resumed');
  await tapControl(screen.getByRole('button', { name: '終了して保存', exact: true }));
  await expect(screen.getByRole('button', { name: '終了して保存', exact: true })).not.toBeVisible();
  await expect.poll(async () => {
    const records = readMeetings(database) ?? [];
    return records.some((record: any) =>
      record.id === firstDraft.id && record.title === recordingTitle);
  }).toBe(true);
  expect(existsSync(audio)).toBe(true);
  expect(statSync(audio).size).toBeGreaterThan(0);
  const audioInfo = execFileSync('/usr/bin/afinfo', [audio], { encoding: 'utf8', timeout: 10_000 });
  expect(audioInfo).toMatch(/44100 Hz/);
  expect(audioInfo).toMatch(/aac/);
  expect(audioInfo).toMatch(/audio packets: [1-9]/);
  console.log(audioInfo);
  const decodeRoot = mkdtempSync(join(process.env.MEMORA_CHECK_TMPDIR ?? tmpdir(), 'memora-aac-'));
  const decoded = join(decodeRoot, 'decoded.wav');
  try {
    execFileSync('/usr/bin/afconvert', ['-f', 'WAVE', '-d', 'LEI16', audio, decoded], { timeout: 10_000 });
    const decodedInfo = execFileSync('/usr/bin/afinfo', [decoded], { encoding: 'utf8', timeout: 10_000 });
    expect(decodedInfo).toMatch(/44100 Hz/);
    const originalDuration = Number(audioInfo.match(/estimated duration: ([0-9.]+)/)![1]);
    const decodedDuration = Number(decodedInfo.match(/estimated duration: ([0-9.]+)/)![1]);
    expect(Math.abs(originalDuration - decodedDuration)).toBeLessThan(0.001);
    expect(statSync(decoded).size).toBeGreaterThan(0);
    console.log('AAC fully decoded to PCM with matching duration: ' + decodedDuration);
  } finally {
    if (existsSync(decoded)) rmSync(decoded);
    rmdirSync(decodeRoot);
  }
  expect(draft()).toBeNull();
});
