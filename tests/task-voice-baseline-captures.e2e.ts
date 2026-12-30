import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { appDataContainer, readMeetings, sql, writeMeetings } from './sqlite-fixture-helpers';
import { launchMemora, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';
import { captureTitled } from './visual-capture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 500) => new Promise<void>(resolve => { setTimeout(resolve, ms); });
const escaped = (value: string) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const appleSeconds = (date: Date) => date.getTime() / 1000 - 978_307_200;
const fixedDate = (year: number, month: number, day: number, hour = 10, minute = 0) =>
  appleSeconds(new Date(Date.UTC(year, month - 1, day, hour - 9, minute)));
const referenceNow = (offsetSeconds = 0) => Date.now() / 1000 - 978_307_200 + offsetSeconds;
const hexJson = (value: unknown) => Buffer.from(JSON.stringify(value)).toString('hex');

async function captureBoth(app: any, device: any, screen: any, name: string) {
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(650);
    expect(await captureTitled(app, screen, `${name}-${appearance}`)).toBe(true);
  }
  await device.setAppearance('light');
  await settle(400);
}

async function freshContainer(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  const container = appDataContainer(identity.bundleId!);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  await device.closeApp();
  return { bundleId: identity.bundleId!, container, database };
}

async function openFixture(app: any, device: any, screen: any, bundleId: string, launchArguments: string[] = []) {
  for (let attempt = 0; attempt < 2; attempt += 1) {
    await device.openApp(bundleId, { relaunch: true, launchArguments });
    try {
      await expect(screen.getByLabel('メニュー').first()).toBeVisible({ timeout: 8_000 });
      return;
    } catch {
      await settle(700);
    }
  }
  await requireRootMenu(app, screen);
}

function seedDocuments(database: string, documents: Record<string, unknown>) {
  const statements = Object.entries(documents).map(([key, value]) =>
    `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('${key}',X'${hexJson(value)}',0);`);
  if (statements.length) sql(database, statements.join(' '));
}

function trayWav(seconds: number, sampleRate = 16_000): Buffer {
  const samples = seconds * sampleRate;
  const dataSize = samples * 2;
  const buffer = Buffer.alloc(44 + dataSize);
  buffer.write('RIFF', 0); buffer.writeUInt32LE(36 + dataSize, 4); buffer.write('WAVE', 8);
  buffer.write('fmt ', 12); buffer.writeUInt32LE(16, 16); buffer.writeUInt16LE(1, 20);
  buffer.writeUInt16LE(1, 22); buffer.writeUInt32LE(sampleRate, 24);
  buffer.writeUInt32LE(sampleRate * 2, 28); buffer.writeUInt16LE(2, 32); buffer.writeUInt16LE(16, 34);
  buffer.write('data', 36); buffer.writeUInt32LE(dataSize, 40);
  for (let index = 0; index < samples; index += 1) {
    const t = index / sampleRate;
    const envelope = 0.10 + 0.36 * Math.abs(Math.sin(t * 1.35 + 0.4))
      * (0.55 + 0.45 * Math.abs(Math.sin(t * 0.37)));
    const voice = 0.62 * Math.sin(2 * Math.PI * 185 * t)
      + 0.28 * Math.sin(2 * Math.PI * 370 * t + 0.7)
      + 0.10 * Math.sin(2 * Math.PI * 555 * t + 1.3);
    const sample = Math.max(-1, Math.min(1, envelope * voice));
    buffer.writeInt16LE(Math.round(sample * 32_767), 44 + index * 2);
  }
  return buffer;
}

function seedAudio(container: string, name: string, seconds = 60) {
  const recordings = join(container, 'Documents', 'Recordings');
  mkdirSync(recordings, { recursive: true });
  writeFileSync(join(recordings, name), trayWav(seconds));
}

function baseMeeting(id: string, title: string, createdAt: number, overrides: Record<string, unknown> = {}) {
  return {
    id, title, createdAt, duration: 2880, source: 'recording', status: { ready: {} },
    summary: '## 話し合ったこと\n\n次の手順と担当を確認しました。決まったことと、まだ決めていないことを分けて残します。',
    keyPoints: [], decisions: [], openQuestions: [], transcript: [],
    ...overrides,
  };
}

function baseTask(id: string, title: string, meetingID: string | null, overrides: Record<string, unknown> = {}) {
  return { id, title, meetingID, detail: '', isCompleted: false, ...overrides };
}

function voiceTranscript(prefix: string) {
  return [
    { id: randomUUID(), speaker: '話者1', speakerIsCertain: false, timestamp: 0, endTime: 7,
      speakerID: `${prefix}-a`, identificationStatus: 'anonymous', text: '予算は、私のほうで2案作ります。' },
    { id: randomUUID(), speaker: '話者1', speakerIsCertain: false, timestamp: 7, endTime: 14,
      speakerID: `${prefix}-a`, identificationStatus: 'anonymous', text: '期限は来週の金曜にします。' },
    { id: randomUUID(), speaker: '話者2', speakerIsCertain: false, timestamp: 14, endTime: 20,
      speakerID: `${prefix}-b`, identificationStatus: 'anonymous', text: '15日だと、直す時間が足りません。' },
    { id: randomUUID(), speaker: '話者2', speakerIsCertain: false, timestamp: 20, endTime: 26,
      speakerID: `${prefix}-b`, identificationStatus: 'anonymous', text: '来週の金曜なら間に合います。' },
    { id: randomUUID(), speaker: '話者3', speakerIsCertain: false, timestamp: 26, endTime: 33,
      speakerID: `${prefix}-c`, identificationStatus: 'anonymous', text: '使ってもらってから、日を決めませんか。' },
    { id: randomUUID(), speaker: '話者3', speakerIsCertain: false, timestamp: 33, endTime: 41,
      speakerID: `${prefix}-c`, identificationStatus: 'anonymous', text: '次の会議でまた相談しましょう。' },
  ];
}

function seedTaskFixture(database: string, container: string) {
  const people = [
    { id: randomUUID(), name: '田中', note: null },
    { id: randomUUID(), name: '佐藤', note: null },
    { id: randomUUID(), name: '鈴木', note: null },
  ];
  const [tanaka, sato, suzuki] = people;
  const oneID = randomUUID();
  const threeID = randomUUID();
  const uncertainID = randomUUID();
  const oldID = randomUUID();
  const extraID = randomUUID();
  const recent = referenceNow(-120);
  const fixedMeeting = fixedDate(2026, 12, 20, 10);
  const meetingSummary = '## 公開の日を決める\n\n公開は、試した結果を見て決めます。予算の案は2つ作り、次の会議で比べます。\n\n- 公開範囲は社内に限定する\n- 来週の水曜までに最終確認する';

  const segA = randomUUID();
  const segB = randomUUID();
  seedAudio(container, 'task-one.wav', 30);
  seedAudio(container, 'task-three.wav', 30);
  const meetings = [
    baseMeeting(oneID, '製品会議', fixedMeeting, {
      duration: 2880, audioURL: 'task-one.wav', summary: meetingSummary,
      decisions: ['公開の日は、試した結果を見て決める'],
      openQuestions: ['予算の案はどちらを先に試すか'],
      participantIDs: [tanaka.id, sato.id],
      transcript: [
        { id: randomUUID(), speaker: '田中', speakerIsCertain: true, timestamp: 12, text: '公開の日は、試した結果を見て決めます。' },
        { id: randomUUID(), speaker: '自分', speakerIsCertain: true, timestamp: 48, text: '予算の案を2つ作って、次の会議で比べます。' },
      ],
    }),
    baseMeeting(threeID, '定例の打ち合わせ', fixedMeeting - 86_400, {
      duration: 1800, audioURL: 'task-three.wav',
      summary: '## 今週の進み具合\n\n見積もり、議事録、次回の日程を確認しました。どれも今週中に終える予定です。',
      participantIDs: [tanaka.id, suzuki.id],
      transcript: [
        { id: randomUUID(), speaker: '田中', speakerIsCertain: true, timestamp: 10, text: '見積もりは明日までに送ります。' },
      ],
    }),
    baseMeeting(uncertainID, '宿題の確認', fixedMeeting - 2 * 86_400, {
      duration: 2400,
      summary: '## 宿題を分ける\n\n声が重なった発言と、返事が聞こえなかった宿題を分けます。',
      participantIDs: [tanaka.id, sato.id, suzuki.id],
      transcript: [
        { id: segB, speaker: '佐藤', speakerIsCertain: true, timestamp: 580, endTime: 587, text: '鈴木さん、お願いします。' },
        { id: segA, speaker: '田中', speakerIsCertain: true, timestamp: 1865, endTime: 1872, text: 'じゃあ、こっちでやっておきます。' },
      ],
    }),
    baseMeeting(oldID, '9月の定例', fixedDate(2026, 9, 10, 10), {
      duration: 1800, summary: '## 9月の確認\n\n古い宿題を確認しました。',
      participantIDs: [tanaka.id],
    }),
    baseMeeting(extraID, '進行中の案件', fixedDate(2026, 12, 19, 15), {
      duration: 1500, summary: '## 日々の作業\n\n進行中の作業をまとめています。',
    }),
  ];

  const due = (month: number, day: number) => fixedDate(2026, month, day, 9);
  const fresh = (task: Record<string, unknown>) => baseTask(randomUUID(), task.title as string, task.meetingID as string,
    { ...task, ownedByMe: true, trail: { reason: 'tookItOn', createdAt: recent, movedAt: recent } });
  const tasks = [
    fresh({ title: '予算の案を2つ作る', meetingID: oneID, dueDate: due(12, 25) }),
    fresh({ title: '見積もりを送る', meetingID: threeID, dueDate: due(12, 24) }),
    fresh({ title: '議事録を共有する', meetingID: threeID }),
    fresh({ title: '次回の日程を決める', meetingID: threeID }),
    fresh({ title: '会場の候補を集める', meetingID: extraID, dueDate: due(10, 10) }),
    fresh({ title: '参加者に日程を聞く', meetingID: extraID, dueDate: due(10, 12) }),
    fresh({ title: '資料の下書きを作る', meetingID: extraID, dueDate: due(10, 15) }),
    fresh({ title: '予算の上限を確認する', meetingID: extraID, dueDate: due(10, 18) }),
    fresh({ title: '機材の貸し出しを確認する', meetingID: extraID, dueDate: due(10, 20) }),
    fresh({ title: '当日の進行表を作る', meetingID: extraID, dueDate: due(10, 22) }),
    fresh({ title: '共有フォルダを整理する', meetingID: extraID, dueDate: due(10, 24) }),
    fresh({ title: '振り返りのメモを残す', meetingID: extraID, dueDate: due(10, 26) }),
    fresh({ title: '公開の日を決める', meetingID: uncertainID, dueDate: due(12, 26) }),
    baseTask(randomUUID(), 'アンケートの質問を考える', uncertainID, {
      ownerNeedsConfirmation: true,
      trail: { reason: 'voiceUnknown', spokenOwner: '私', segmentID: segA, createdAt: recent },
    }),
    baseTask(randomUUID(), '看板の会社に電話する', uncertainID, {
      ownerNeedsConfirmation: true,
      trail: { reason: 'noAnswer', segmentID: segB, createdAt: recent },
    }),
    baseTask(randomUUID(), '古い見積もりを確認する', oldID, {
      ownedByMe: true, trail: { reason: 'tookItOn', createdAt: fixedDate(2026, 9, 10, 10), movedAt: fixedDate(2026, 9, 10, 10) },
    }),
    baseTask(randomUUID(), '昔の議事録を共有する', oldID, {
      ownedByMe: true, trail: { reason: 'tookItOn', createdAt: fixedDate(2026, 9, 10, 10), movedAt: fixedDate(2026, 9, 10, 10) },
    }),
    baseTask(randomUUID(), '前回の資料を整理する', oldID, {
      ownedByMe: true, trail: { reason: 'tookItOn', createdAt: fixedDate(2026, 9, 10, 10), movedAt: fixedDate(2026, 9, 10, 10) },
    }),
  ];
  writeMeetings(database, meetings);
  seedDocuments(database, { memoraPeople: people, memoraTasks: tasks });
  return { oneID, threeID, uncertainID, oldID };
}

async function openMeetingByTitle(app: any, device: any, screen: any, title: string) {
  await tapTab(screen, 'ホーム');
  const row = screen.getByText(new RegExp('(?:^|_)' + escaped(title) + '$')).first();
  await expect(row).toBeVisible({ timeout: 20_000 });
  await tapControl(row);
  await expect(screen.getByTestId('BackButton').first()).toBeVisible({ timeout: 10_000 });
}

async function back(screen: any) {
  const button = screen.getByTestId('BackButton').first();
  for (let attempt = 0; attempt < 2; attempt += 1) {
    await tapControl(button).catch(() => {});
    try {
      await expect(button).not.toBeVisible({ timeout: 4_000 });
      return;
    } catch {}
  }
}

async function openSettingsCategory(screen: any, id: string) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  const row = screen.getByTestId(`settings.category.${id}`).first();
  await scrollToControl(screen, row);
  await tapControl(row);
  await expect(screen.getByTestId('BackButton').first()).toBeVisible({ timeout: 8_000 });
}

test('visual regression: task strip, owner review, tasks bottom and resting tasks', { timeout: 900_000 }, async ({ app, device, screen }) => {
  const { bundleId, container, database } = await freshContainer(app, device, screen);
  seedTaskFixture(database, container);
  await openFixture(app, device, screen, bundleId);

  await openMeetingByTitle(app, device, screen, '製品会議');
  await expect(screen.getByText('自分の宿題はこの1つ', { exact: true })).toBeVisible();
  await settle(450);
  await captureBoth(app, device, screen, 'qa-meeting-own-tasks-one');
  await back(screen);

  await openMeetingByTitle(app, device, screen, '定例の打ち合わせ');
  await expect(screen.getByText('自分の宿題は3つ', { exact: true })).toBeVisible();
  await settle(450);
  await captureBoth(app, device, screen, 'qa-meeting-own-tasks-three');
  await back(screen);

  await openMeetingByTitle(app, device, screen, '宿題の確認');
  await expect(screen.getByTestId('meeting.ownTasks.confirm')).toBeVisible();
  await expect(screen.getByText('自分の宿題はこの1つ', { exact: true })).toBeVisible();
  await settle(450);
  await captureBoth(app, device, screen, 'qa-meeting-own-tasks-uncertain');
  await tapControl(screen.getByTestId('meeting.ownTasks.confirm'));
  await expect(screen.getByText('自分のものですか？', { exact: true }).last()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText('アンケートの質問を考える', { exact: true })).toBeVisible();
  await settle(500);
  await captureBoth(app, device, screen, 'qa-task-owner-review');
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await settle(450);
  await back(screen);

  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name: 'タスク', exact: true }).last());
  await expect(screen.getByRole('button', { name: 'タスクを追加', exact: true }).last()).toBeVisible();
  const restingRow = screen.getByTestId('tasks.resting');
  for (let swipe = 0; swipe < 18; swipe += 1) {
    const box = await restingRow.boundingBox().catch(() => null);
    if (box && box.y >= 360 && box.y + box.height <= 760) break;
    await screen.swipe({ from: { x: 215, y: 740 }, to: { x: 215, y: 380 }, duration: 500 });
    await settle(250);
  }
  await expect(restingRow).toBeVisible();
  await expect(screen.getByTestId('tasks.confirm')).toBeVisible();
  await settle(450);
  await captureBoth(app, device, screen, 'qa-tasks-bottom');

  await tapControl(restingRow);
  await expect(screen.getByText('しばらく動いていない', { exact: true }).last()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText('古い見積もりを確認する', { exact: true })).toBeVisible();
  await settle(500);
  await captureBoth(app, device, screen, 'qa-resting-tasks');
});

function seedVoiceFixture(database: string, container: string, options: { withSato?: boolean; speakerPrefix?: string } = {}) {
  const satoID = randomUUID();
  const tanakaID = randomUUID();
  const people = [
    { id: satoID, name: '佐藤', note: null },
    { id: tanakaID, name: '田中', note: null },
  ];
  const now = fixedDate(2026, 12, 26, 10);
  const currentID = randomUUID();
  const otherID = randomUUID();
  const audioName = `${options.speakerPrefix ?? 'voice'}-capture.wav`;
  seedAudio(container, audioName, 60);
  const transcript = options.withSato
    ? [
      { id: randomUUID(), speaker: '話者1', speakerIsCertain: false, timestamp: 0, endTime: 7,
        speakerID: 'voice-sato', identificationStatus: 'anonymous', text: '来週の金曜までに見積もりを出します。' },
      { id: randomUUID(), speaker: '話者1', speakerIsCertain: false, timestamp: 7, endTime: 14,
        speakerID: 'voice-sato', identificationStatus: 'anonymous', text: '担当は私のほうで進めます。' },
      { id: randomUUID(), speaker: '話者2', speakerIsCertain: false, timestamp: 14, endTime: 22,
        speakerID: 'voice-other', identificationStatus: 'anonymous', text: 'では、確認しておきます。' },
    ]
    : voiceTranscript(options.speakerPrefix ?? 'voice');
  const current = baseMeeting(currentID, options.withSato ? '見積もりの相談' : '製品会議', now, {
    duration: 60, audioURL: audioName, participantIDs: [satoID, tanakaID],
    summary: '## 話し合ったこと\n\n担当と期限を確認しました。', transcript,
  });
  const meetings = [current];
  if (options.withSato) {
    meetings.push(baseMeeting(otherID, '前回の定例', now - 86_400, {
      duration: 1800, participantIDs: [satoID], summary: '## 前回の確認\n\n前回の打ち合わせです。',
    }));
  }
  writeMeetings(database, meetings);
  seedDocuments(database, { memoraPeople: people, memoraTasks: [] });
  return { currentID, audioName };
}

test('visual regression: speaker naming over a recording with three voices', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const { bundleId, container, database } = await freshContainer(app, device, screen);
  seedVoiceFixture(database, container, { speakerPrefix: 'naming' });
  await openFixture(app, device, screen, bundleId);
  await openMeetingByTitle(app, device, screen, '製品会議');
  const later = screen.getByRole('button', { name: 'あとで', exact: true });
  await expect(later).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByText('3人の声がありました。1回えらぶと、この録音の全部の発言に名前が付きます。', { exact: true })).toBeVisible();
  await expect(screen.getByText('分からない声', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '自分', exact: true }).first());
  await expect(screen.getByRole('button', { name: 'これで決める', exact: true })).toBeEnabled();
  await settle(500);
  await captureBoth(app, device, screen, 'qa-speaker-naming');
});

test('visual regression: own voice picker from a recorded voice', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const { bundleId, container, database } = await freshContainer(app, device, screen);
  seedVoiceFixture(database, container, { speakerPrefix: 'pick' });
  await openFixture(app, device, screen, bundleId);
  await openSettingsCategory(screen, 'voice');
  const pick = screen.getByTestId('settings.ownVoicePick').first();
  await scrollToControl(screen, pick);
  await tapControl(pick);
  await expect(screen.getByText('この中の、どれが自分の声ですか？', { exact: true })).toBeVisible({ timeout: 10_000 });
  const firstVoice = screen.getByRole('button', { name: /予算は、私のほうで2案作ります/ }).first();
  await expect(firstVoice).toBeVisible();
  await tapControl(firstVoice);
  await expect(screen.getByRole('button', { name: 'この声を登録', exact: true })).toBeEnabled();
  await settle(500);
  await captureBoth(app, device, screen, 'qa-own-voice-pick');
});

test('visual regression: voice memory for own voice', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const { bundleId, container, database } = await freshContainer(app, device, screen);
  seedVoiceFixture(database, container, { speakerPrefix: 'memory-own' });
  await openFixture(app, device, screen, bundleId);
  await openMeetingByTitle(app, device, screen, '製品会議');
  await expect(screen.getByRole('button', { name: 'あとで', exact: true })).toBeVisible({ timeout: 15_000 });
  await tapControl(screen.getByRole('button', { name: '自分', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'これで決める', exact: true }));
  await expect(screen.getByText(/次の録音からも、[\s\S]*?自分の声を見分けますか/)).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByText('自分の宿題だけを、タスクに入れられます。', { exact: true })).toBeVisible();
  await settle(500);
  await captureBoth(app, device, screen, 'qa-voice-memory-own');
});

test('visual regression: voice memory for someone else', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const { bundleId, container, database } = await freshContainer(app, device, screen);
  seedVoiceFixture(database, container, { withSato: true });
  await openFixture(app, device, screen, bundleId);
  await openMeetingByTitle(app, device, screen, '見積もりの相談');
  await expect(screen.getByRole('button', { name: 'あとで', exact: true })).toBeVisible({ timeout: 15_000 });
  await tapControl(screen.getByRole('button', { name: '佐藤', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'これで決める', exact: true }));
  await expect(screen.getByText(/次の録音からも、[\s\S]*?佐藤さんの声を見分けますか/)).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByText('佐藤さんに伝えて、いいと言われた', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('voice.memory.learn')).toBeDisabled();
  await settle(500);
  await captureBoth(app, device, screen, 'qa-voice-memory-other');
});

test('visual regression: read-aloud answer highlights one phrase', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const { bundleId } = await freshContainer(app, device, screen);
  await openFixture(app, device, screen, bundleId, ['-MEMORA_UI_PREVIEW', 'ask-answer-fixture']);
  await expect(screen.getByTestId('root.tab.askAI')).toBeSelected({ timeout: 10_000 });
  await expect(screen.getByText(/来週の打ち合わせに向けて、決まったことを整理して/).last()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText(/公開範囲は社内に限定し/).last()).toBeVisible();
  await tapControl(screen.getByLabel('回答のその他の操作').first());
  await tapControl(screen.getByRole('button', { name: '読み上げ', exact: true }));
  await expect(screen.getByRole('button', { name: '読み上げを停止', exact: true })).toBeVisible({ timeout: 8_000 });
  await expect(screen.getByText(/公開範囲は社内に限定し/).last()).toBeVisible();
  await settle(500);
  await captureBoth(app, device, screen, 'qa-answer-reading');
});

test('visual regression: playback waveform opened from the playback bar', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const { bundleId, container, database } = await freshContainer(app, device, screen);
  const meetingID = randomUUID();
  const audioName = 'playback-waveform.wav';
  seedAudio(container, audioName, 60);
  writeMeetings(database, [baseMeeting(meetingID, '再生の確認', fixedDate(2026, 12, 26, 10), {
    duration: 60, audioURL: audioName,
    summary: '## 再生の確認\n\n音声の波を開いた状態を確認します。',
    transcript: [
      { id: randomUUID(), speaker: '田中', speakerIsCertain: true, timestamp: 0, endTime: 7, text: '最初の発言です。' },
      { id: randomUUID(), speaker: '佐藤', speakerIsCertain: true, timestamp: 28, endTime: 35, text: '次の発言です。' },
      { id: randomUUID(), speaker: '田中', speakerIsCertain: true, timestamp: 48, endTime: 55, text: '最後の発言です。' },
    ],
  })]);
  await openFixture(app, device, screen, bundleId, ['-MEMORA_UI_PREVIEW', 'playback-waveform-open']);
  await openMeetingByTitle(app, device, screen, '再生の確認');
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: '再生', exact: true }).first());
  const position = screen.getByLabel('再生位置').first();
  await expect(position).toBeVisible({ timeout: 10_000 });
  await tapControl(screen.getByRole('button', { name: '一時停止', exact: true }).first());
  await settle(350);
  const scrubber = screen.getByLabel('再生位置').first();
  const box = await scrubber.boundingBox();
  if (!box) throw new Error('Playback scrubber is not measurable');
  const y = box.y + box.height / 2;
  const targetX = box.x + box.width * 0.2;
  await screen.swipe({ from: { x: box.x + box.width * 0.5, y }, to: { x: targetX, y }, duration: 450 });
  await expect(screen.getByLabel('再生位置').last()).toHaveValue(/^0:1[0-4] \/ 1:00$/);
  await settle(1_200);
  await captureBoth(app, device, screen, 'qa-playback-waveform-open');
});

async function revealForCapture(screen: any, control: any, maxBottom = 690) {
  for (let swipe = 0; swipe < 16; swipe += 1) {
    const box = await control.boundingBox().catch(() => null);
    if (box && box.y >= 220 && box.y + box.height <= maxBottom) return;
    if (box && box.y < 220) {
      await screen.swipe({ from: { x: 215, y: 430 }, to: { x: 215, y: 560 }, duration: 650 });
    } else {
      await screen.swipe({ from: { x: 215, y: 620 }, to: { x: 215, y: 470 }, duration: 650 });
    }
    await settle(350);
  }
  await expect(control).toBeVisible();
}

test('visual regression: largest Dynamic Type on the first three task screens', { timeout: 900_000 }, async ({ app, device, screen }) => {
  const udid = process.env.MEMORA_E2E_SIMULATOR;
  if (!udid) throw new Error('MEMORA_E2E_SIMULATOR is required to set Dynamic Type on the dedicated simulator');
  const size = (...args: string[]) => execFileSync('xcrun', ['simctl', 'ui', udid, 'content_size', ...args], { encoding: 'utf8' }).trim();
  const previous = size();
  if (!/^(extra-small|small|medium|large|extra-large|extra-extra-large|extra-extra-extra-large|accessibility-medium|accessibility-large|accessibility-extra-large|accessibility-extra-extra-large|accessibility-extra-extra-extra-large)$/.test(previous)) {
    throw new Error('Unknown text size; refusing to alter the simulator setting');
  }
  const { bundleId, container, database } = await freshContainer(app, device, screen);
  const { oneID, threeID, uncertainID } = seedTaskFixture(database, container);
  const allMeetings = readMeetings(database) ?? [];
  const screens = [
    { id: oneID, title: '製品会議', marker: () => screen.getByText('12/25(金)', { exact: true }).first(), maxBottom: 480, name: 'qa-ax-meeting-own-tasks-one' },
    { id: threeID, title: '定例の打ち合わせ', marker: () => screen.getByText('次回の日程を決める', { exact: true }).first(), maxBottom: 690, name: 'qa-ax-meeting-own-tasks-three' },
    { id: uncertainID, title: '宿題の確認', marker: () => screen.getByTestId('meeting.ownTasks.confirm'), maxBottom: 690, name: 'qa-ax-meeting-own-tasks-uncertain' },
  ];
  try {
    size('accessibility-extra-extra-extra-large');
    await settle(700);
    for (const entry of screens) {
      await device.closeApp();
      writeMeetings(database, allMeetings.filter(meeting => meeting.id === entry.id));
      await openFixture(app, device, screen, bundleId);
      await openMeetingByTitle(app, device, screen, entry.title);
      await revealForCapture(screen, entry.marker(), entry.maxBottom);
      await settle(500);
      await captureBoth(app, device, screen, entry.name);
    }
  } finally {
    size(previous);
    await device.setAppearance('light');
  }
});
