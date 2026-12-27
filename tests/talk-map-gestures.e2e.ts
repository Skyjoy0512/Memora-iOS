import { randomUUID } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { appDataContainer, writeMeetings } from './sqlite-fixture-helpers';
import { launchMemora, tapControl, tapTab } from './ui-helpers';

function silentWav(seconds: number, sampleRate = 8000): Buffer {
  const dataSize = seconds * sampleRate * 2;
  const buffer = Buffer.alloc(44 + dataSize);
  buffer.write('RIFF', 0); buffer.writeUInt32LE(36 + dataSize, 4); buffer.write('WAVE', 8);
  buffer.write('fmt ', 12); buffer.writeUInt32LE(16, 16); buffer.writeUInt16LE(1, 20);
  buffer.writeUInt16LE(1, 22); buffer.writeUInt32LE(sampleRate, 24);
  buffer.writeUInt32LE(sampleRate * 2, 28); buffer.writeUInt16LE(2, 32); buffer.writeUInt16LE(16, 34);
  buffer.write('data', 36); buffer.writeUInt32LE(dataSize, 40);
  return buffer;
}

test('talk map: tap seeks, horizontal drag seeks and vertical drag scrolls the page', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const { bundleId } = await device.foregroundApp();
  await device.closeApp();
  const container = appDataContainer(bundleId!);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  const audioName = 'talkmap-gestures.wav';
  const recordings = join(container, 'Documents', 'Recordings');
  mkdirSync(recordings, { recursive: true });
  writeFileSync(join(recordings, audioName), silentWav(60));
  const now = Date.now() / 1000 - 978_307_200;
  const segments = Array.from({ length: 8 }, (_, index) => ({
    id: randomUUID(), speaker: index % 2 === 0 ? '田中' : '佐藤', speakerIsCertain: true,
    timestamp: 2 + index * 7, text: `発言${index + 1}：トークマップと文字起こしの確認用テキストです。`,
  }));
  const record = {
    id: randomUUID(), title: 'トークマップ検証', createdAt: now, duration: 60, source: 'importFile',
    status: { ready: {} }, summary: 'トークマップの確認用です。', keyPoints: [], decisions: [],
    openQuestions: [], transcript: segments, notes: '', audioURL: audioName,
    privacy: { classification: 'general', allowsCloudAI: false, allowsAutomaticAgentAccess: false,
      allowsAutomaticWebhook: false, allowsTeamSharing: false, updatedAt: now },
  };
  writeMeetings(database, [record]);
  await app.restart();
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: /^すべてのファイル、/ }));
  await tapControl(screen.getByRole('button', { name: /^トークマップ検証/ }).first());
  await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }).last());
  const map = screen.getByLabel('だれが、いつ話したか').first();
  await expect(map).toBeVisible();
  const box = (await map.boundingBox())!;
  const overlayLeft = box.x + 40;
  const overlayY = box.y + 28;

  // 1. Tap seeks and starts playback near the tapped speech.
  await screen.tapAt({ x: overlayLeft + 100, y: overlayY });
  await expect(screen.getByLabel('一時停止').first()).toBeVisible({ timeout: 5_000 });
  await expect(screen.getByLabel('再生位置').last()).toHaveValue(/^0:(19|2[0-3]) \/ 1:00$/);
  await tapControl(screen.getByLabel('一時停止').first());
  await expect(screen.getByLabel('一時停止')).toHaveCount(0);

  // 2. Horizontal drag snaps to the target time and starts playback there.
  await screen.swipe({
    from: { x: overlayLeft + 40, y: overlayY },
    to: { x: overlayLeft + 260, y: overlayY },
    duration: 700,
  });
  await expect(screen.getByLabel('一時停止').first()).toBeVisible({ timeout: 5_000 });
  await expect(screen.getByLabel('再生位置').last()).toHaveValue(/^0:5[1-7] \/ 1:00$/);
  await tapControl(screen.getByLabel('一時停止').first());
  await expect(screen.getByLabel('一時停止')).toHaveCount(0);
  await expect(screen.getByLabel('再生位置').last()).toHaveValue(/^0:5[1-7] \/ 1:00$/);

  // 3. Vertical drag stays with the surrounding scroll view and does not seek.
  const beforeY = (await map.boundingBox())!.y;
  await screen.swipe({
    from: { x: overlayLeft + 150, y: overlayY },
    to: { x: overlayLeft + 150, y: box.y - 120 },
    duration: 700,
  });
  await expect.poll(async () => (await map.boundingBox())?.y ?? beforeY).toBeLessThan(beforeY - 40);
  await expect(screen.getByLabel('一時停止')).toHaveCount(0);
  await expect(screen.getByLabel('再生位置').last()).toHaveValue(/^0:5[1-7] \/ 1:00$/);
  await app.screenshot('talk-map-gestures');
});
