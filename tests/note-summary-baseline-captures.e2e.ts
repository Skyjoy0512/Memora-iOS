import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { join } from 'node:path';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { appDataContainer, writeMeetings } from './sqlite-fixture-helpers';
import { launchMemora, requireRootMenu, tapControl, tapTab } from './ui-helpers';
import { captureTitled } from './visual-capture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 500) => new Promise<void>(resolve => { setTimeout(resolve, ms); });
const referenceNow = (offsetSeconds = 0) => Date.now() / 1000 - 978_307_200 + offsetSeconds;

async function freshApp(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  const container = appDataContainer(identity.bundleId!);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  await device.closeApp();
  return { bundleId: identity.bundleId!, container, database };
}

async function openFixture(app: any, device: any, screen: any, bundleId: string, fixture: string) {
  await device.openApp(bundleId, { relaunch: true, launchArguments: ['-MEMORA_UI_PREVIEW', fixture] });
  await settle(1_400);
}

async function captureBoth(app: any, device: any, screen: any, name: string) {
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(700);
    expect(await captureTitled(app, screen, `${name}-${appearance}`)).toBe(true);
  }
  await device.setAppearance('light');
  await settle(350);
}

test('note summary baseline captures: cover, body, thread and continuation', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const { bundleId } = await freshApp(app, device, screen);
  await openFixture(app, device, screen, bundleId, 'note-summary-fixture');
  const coverLine = screen.getByText('公開の日は、試した結果を見て決める', { exact: true }).first();
  await expect(coverLine).toBeVisible({ timeout: 20_000 });
  await settle(700);
  await captureBoth(app, device, screen, 'qa-note-summary-top');

  // Middle: the list rows with the other people's faces and due dates right.
  await screen.swipe({ from: { x: 220, y: 760 }, to: { x: 220, y: 300 }, duration: 500 });
  await settle(700);
  expect(await captureTitled(app, screen, 'qa-note-summary-middle-light')).toBe(true);
  await device.setAppearance('dark');
  await settle(650);
  expect(await captureTitled(app, screen, 'qa-note-summary-middle-dark')).toBe(true);
  await device.setAppearance('light');
  await settle(350);

  // Bottom: what was talked about and the numbers and dates that came out.
  const figures = screen.getByText('出てきた数と日', { exact: true }).first();
  for (let attempt = 0; attempt < 10; attempt++) {
    const box = await figures.boundingBox().catch(() => null);
    if (box && box.y >= 140 && box.y + box.height <= 740) break;
    await screen.swipe({ from: { x: 220, y: 740 }, to: { x: 220, y: 320 }, duration: 500 });
    await settle(300);
  }
  await expect(figures).toBeVisible();
  await settle(350);
  await captureBoth(app, device, screen, 'qa-note-summary-bottom');

  await openFixture(app, device, screen, bundleId, 'note-thread-fixture');
  await expect(screen.getByText('公開の日は、試した結果を見て決める', { exact: true }).first()).toBeVisible({ timeout: 20_000 });
  await settle(700);
  await captureBoth(app, device, screen, 'qa-note-thread');

  // Two different titles with two shared speakers and one shared subject ask
  // once whether they belong together.
  await device.closeApp();
  const database = join(appDataContainer(bundleId), 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  const newestID = randomUUID();
  const earlierID = randomUUID();
  const newestTranscript = [
    { id: randomUUID(), speaker: '田中', speakerIsCertain: true, timestamp: 10, text: '公開は1月15日の予定でした。日はいったん決めずに、試した結果を見て決めましょう。' },
    { id: randomUUID(), speaker: '佐藤', speakerIsCertain: true, timestamp: 40, text: '2月10日の催しには、間に合えば出します。' },
  ];
  const earlierTranscript = [
    { id: randomUUID(), speaker: '田中', speakerIsCertain: true, timestamp: 10, text: '公開は1月22日に延ばす案です。' },
    { id: randomUUID(), speaker: '佐藤', speakerIsCertain: true, timestamp: 30, text: '少しなら待てます。' },
  ];
  const summaryVersion = (id: string, meetingID: string, markdown: string, line: string, transcript: any[], firstQuote: string, secondQuote: string) => {
    const versionID = randomUUID();
    return {
      id: versionID, sourceRecordID: meetingID, templateID: 'market.regular', summaryLength: 'standard',
      displayOrder: 'importance', generatedAt: referenceNow(-3_600), modelInfo: '画面確認用の見本', schemaVersion: 1,
      sections: [], markdown, keyPoints: [], decisions: [], openQuestions: [],
      presentation: {
        sceneID: 'market.regular', line, note: '5人に使ってもらい、直す量を見てから決める',
        views: [{ kind: 'dateMoved', title: line, topic: '公開の日', items: [
          { value: '1月15日', state: 'before', sourceSegmentID: transcript[0].id, quote: firstQuote },
          { value: '未定', state: 'now', sourceSegmentID: transcript[0].id, quote: secondQuote },
        ] }],
        figures: [],
      },
    };
  };
  const newestVersion = summaryVersion(newestID, newestID,
    '公開の日は、試した結果を見て決める。\n\n## 公開の日\n- 田中：日はいったん決めずに、試した結果を見て決めましょう',
    '公開の日は、試した結果を見て決める', newestTranscript, '1月15日の予定', '日はいったん決めずに');
  const earlierVersion = summaryVersion(earlierID, earlierID,
    '前は1月22日に延ばす案でした。', '公開は1月22日に延ばす', earlierTranscript, '1月22日に延ばす', '少しなら待てます');
  writeMeetings(database, [
    { id: newestID, title: '製品会議', createdAt: referenceNow(-3_600), duration: 2_880, source: 'recording',
      status: { ready: {} }, summary: '公開の日は、試した結果を見て決める。', keyPoints: [], decisions: [],
      openQuestions: [], transcript: newestTranscript, activeSummaryVersionID: newestVersion.id, summaryVersions: [newestVersion] },
    { id: earlierID, title: '定例ミーティング', createdAt: referenceNow(-7 * 86_400), duration: 2_400, source: 'recording',
      status: { ready: {} }, summary: '前は1月22日に延ばす案でした。', keyPoints: [], decisions: [],
      openQuestions: [], transcript: earlierTranscript, activeSummaryVersionID: earlierVersion.id, summaryVersions: [earlierVersion] },
  ]);
  await device.openApp(bundleId, { relaunch: true });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');
  const row = screen.getByRole('button', { name: /^製品会議/ }).first();
  await expect(row).toBeVisible({ timeout: 20_000 });
  await tapControl(row);
  const question = screen.getByTestId('note.thread.question').first();
  for (let attempt = 0; attempt < 8; attempt++) {
    const box = await question.boundingBox().catch(() => null);
    if (box && box.y >= 130 && box.y + box.height <= 760) break;
    await screen.swipe({ from: { x: 220, y: 720 }, to: { x: 220, y: 320 }, duration: 500 });
    await settle(300);
  }
  await expect(question).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByRole('button', { name: '続き', exact: true })).toBeVisible();
  await settle(400);
  await captureBoth(app, device, screen, 'qa-note-continuation-question');
});

test('note summary baseline captures: the four picture pages', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const { bundleId } = await freshApp(app, device, screen);
  const pages = [
    ['summary-views-changes', 'qa-summary-views-changes', '公開の日は、試した結果を見て決める'],
    ['summary-views-numbers', 'qa-summary-views-numbers', '来客が、3週続けて増えた'],
    ['summary-views-people', 'qa-summary-views-people', '決めるのは高橋部長'],
    ['summary-views-lists', 'qa-summary-views-lists', '駅に近いのはB、安いのはA'],
  ] as const;
  for (const [fixture, name, marker] of pages) {
    await openFixture(app, device, screen, bundleId, fixture);
    await expect(screen.getByText(marker, { exact: true }).first()).toBeVisible({ timeout: 20_000 });
    await settle(800);
    await captureBoth(app, device, screen, name);
  }
});

test('note summary baseline captures: AI settings', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  const row = screen.getByTestId('settings.category.aiModel').first();
  await expect(row).toBeVisible();
  await tapControl(row);
  await expect(screen.getByTestId('settings.ai.connect')).toBeVisible({ timeout: 15_000 });
  await settle(450);
  await captureBoth(app, device, screen, 'qa-settings-ai');
});

test('note summary baseline captures: largest text on the note top and changes', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const udid = process.env.MEMORA_E2E_SIMULATOR;
  if (!udid) throw new Error('MEMORA_E2E_SIMULATOR is required to set Dynamic Type on the dedicated simulator');
  const size = (...args: string[]) => execFileSync('xcrun', ['simctl', 'ui', udid, 'content_size', ...args], { encoding: 'utf8' }).trim();
  const previous = size();
  if (!/^(extra-small|small|medium|large|extra-large|extra-extra-large|extra-extra-extra-large|accessibility-medium|accessibility-large|accessibility-extra-large|accessibility-extra-extra-large|accessibility-extra-extra-extra-large)$/.test(previous)) {
    throw new Error('Unknown text size; refusing to alter the simulator setting');
  }
  try {
    const { bundleId } = await freshApp(app, device, screen);
    size('accessibility-extra-extra-extra-large');
    await settle(700);
    await openFixture(app, device, screen, bundleId, 'note-summary-fixture');
    await expect(screen.getByText('公開の日は、試した結果を見て決める', { exact: true }).first()).toBeVisible({ timeout: 20_000 });
    await settle(600);
    await captureBoth(app, device, screen, 'qa-ax-note-summary-top');
    await openFixture(app, device, screen, bundleId, 'summary-views-changes');
    await expect(screen.getByText('公開の日は、試した結果を見て決める', { exact: true }).first()).toBeVisible({ timeout: 20_000 });
    await settle(600);
    await captureBoth(app, device, screen, 'qa-ax-summary-views-changes');
  } finally {
    size(previous);
    await device.setAppearance('light');
  }
});
