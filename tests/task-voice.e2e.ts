import { randomUUID } from 'node:crypto';
import { cpSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { appDataContainer, readMeetings, sql, writeMeetings } from './sqlite-fixture-helpers';
import { launchMemora, openTasks, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 350) => new Promise<void>(resolve => { setTimeout(resolve, ms); });
const escaped = (value: string) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const referenceNow = (offsetSeconds = 0) => Date.now() / 1000 - 978307200 + offsetSeconds;
const hexJson = (value: unknown) => Buffer.from(JSON.stringify(value)).toString('hex');

async function freshApp(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  const container = appDataContainer(identity.bundleId!);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  await device.closeApp();
  return { identity, container, database };
}

function seedDocuments(database: string, documents: Record<string, unknown>) {
  const statements = Object.entries(documents).map(([key, value]) =>
    `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('${key}',X'${hexJson(value)}',0);`);
  if (statements.length) sql(database, statements.join(' '));
}

function baseMeeting(id: string, title: string, overrides: Record<string, unknown> = {}) {
  return {
    id, title, createdAt: referenceNow(-3_600), duration: 600, source: 'recording',
    status: { ready: {} }, summary: '## 会議の概要\n検証用の記録です。',
    keyPoints: [], decisions: [], openQuestions: [], transcript: [],
    ...overrides,
  };
}

function baseTask(id: string, title: string, meetingID: string, overrides: Record<string, unknown> = {}) {
  return { id, title, meetingID, detail: '', isCompleted: false, ...overrides };
}

async function openMeeting(app: any, device: any, screen: any, title: string, bundleId: string,
                           launchArguments: string[] = []) {
  await device.openApp(bundleId, { relaunch: true, launchArguments });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');
  const row = screen.getByRole('button', { name: new RegExp('^' + escaped(title)) }).first();
  await expect(row).toBeVisible({ timeout: 20_000 });
  await tapControl(row);
  await expect(screen.getByTestId('BackButton').first()).toBeVisible({ timeout: 10_000 });
}

test('own task appears at the top of the meeting and only own tasks enter the task list', { timeout: 300_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const title = `宿題の分け方 ${randomUUID().slice(0, 6)}`;
  const meetingID = randomUUID();
  const ownTitle = '自分の宿題（検証）';
  const otherTitle = 'ほかの人の宿題（検証）';
  const askTitle = '迷う宿題A（検証）';
  const askTitle2 = '迷う宿題B（検証）';
  const tasks = [
    baseTask(randomUUID(), ownTitle, meetingID, { ownedByMe: true, trail: { reason: 'tookItOn', createdAt: referenceNow(-60) } }),
    baseTask(randomUUID(), otherTitle, meetingID, { ownedByMe: false, assignee: '佐藤', trail: { reason: 'someoneElse', spokenOwner: '佐藤', createdAt: referenceNow(-60) } }),
    baseTask(randomUUID(), askTitle, meetingID, { ownerNeedsConfirmation: true, trail: { reason: 'voiceUnknown', createdAt: referenceNow(-60) } }),
    baseTask(randomUUID(), askTitle2, meetingID, { ownerNeedsConfirmation: true, trail: { reason: 'sameName', createdAt: referenceNow(-60) } }),
  ];
  writeMeetings(database, [baseMeeting(meetingID, title)]);
  seedDocuments(database, { memoraTasks: tasks });

  await openMeeting(app, device, screen, title, identity.bundleId!);
  // The black strip at the top carries the one own task and its note.
  await scrollToControl(screen, screen.getByText(ownTitle, { exact: true }).first(), { minimumY: 130, maximumY: 760 });
  await expect(screen.getByText(ownTitle, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText('自分の宿題はこの1つ', { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: `${ownTitle}を完了にする` }).first()).toBeVisible();
  const confirm = screen.getByTestId('meeting.ownTasks.confirm');
  await expect(confirm).toBeVisible();
  await expect(screen.getByText('2件', { exact: true }).first()).toBeVisible();

  await tapControl(screen.getByTestId('BackButton').first());
  await openTasks(screen);
  await expect(screen.getByText(ownTitle, { exact: true }).first()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText(otherTitle, { exact: true })).toHaveCount(0);
  await expect(screen.getByText(askTitle, { exact: true })).toHaveCount(0);
  await expect(screen.getByText(askTitle2, { exact: true })).toHaveCount(0);
});

test('owner review adds one task as mine, files one as nobody, and keeps that after reopen', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const title = `確かめる宿題 ${randomUUID().slice(0, 6)}`;
  const meetingID = randomUUID();
  const ownTitle = 'もともとの自分の宿題';
  const mineTitle = '迷う宿題A（検証）';
  const nobodyTitle = '迷う宿題B（検証）';
  const tasks = [
    baseTask(randomUUID(), ownTitle, meetingID, { ownedByMe: true }),
    baseTask(randomUUID(), mineTitle, meetingID, { ownerNeedsConfirmation: true, trail: { reason: 'voiceUnknown', createdAt: referenceNow(-60) } }),
    baseTask(randomUUID(), nobodyTitle, meetingID, { ownerNeedsConfirmation: true, trail: { reason: 'noAnswer', createdAt: referenceNow(-60) } }),
  ];
  writeMeetings(database, [baseMeeting(meetingID, title)]);
  seedDocuments(database, { memoraTasks: tasks });

  await openMeeting(app, device, screen, title, identity.bundleId!);
  const confirm = screen.getByTestId('meeting.ownTasks.confirm');
  await scrollToControl(screen, confirm, { minimumY: 130, maximumY: 760 });
  await tapControl(confirm);
  await expect(screen.getByText('自分のものですか？', { exact: true }).last()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText('決めるまで、一覧には入りません。', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: `${mineTitle}は、自分`, exact: true }));
  await tapControl(screen.getByRole('button', { name: `${nobodyTitle}は、だれでもない`, exact: true }));
  await expect(screen.getByText('確かめるものはありません', { exact: true })).toBeVisible({ timeout: 10_000 });
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());

  await expect(screen.getByText('自分の宿題は2つ', { exact: true })).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByRole('button', { name: `${mineTitle}を完了にする` }).first()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await openTasks(screen);
  await expect(screen.getByText(ownTitle, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText(mineTitle, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText(nobodyTitle, { exact: true })).toHaveCount(0);

  // Reopen from a fresh launch: the answers persisted and the list is the same.
  await app.restart();
  await requireRootMenu(app, screen);
  await openTasks(screen);
  await expect(screen.getByText(ownTitle, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText(mineTitle, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText(nobodyTitle, { exact: true })).toHaveCount(0);
  const stored = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraTasks';"));
  expect(stored.find((task: any) => task.title === mineTitle).ownedByMe).toBe(true);
  expect(stored.find((task: any) => task.title === nobodyTitle).ownedByMe).toBe(false);
});

test('unnamed voices ask once, naming one as me files its task, and reopening stays quiet', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const title = `声の宿題 ${randomUUID().slice(0, 6)}`;
  const meetingID = randomUUID();
  const selfSegment = randomUUID();
  const otherSegment = randomUUID();
  const taskTitle = '声で決まる宿題（検証）';
  const transcript = [
    { id: selfSegment, speaker: '話者1', speakerIsCertain: false, timestamp: 0, endTime: 3, speakerID: 'voice-self',
      identificationStatus: 'anonymous', text: '私がやります。' },
    { id: otherSegment, speaker: '話者2', speakerIsCertain: false, timestamp: 3.5, endTime: 6.5, speakerID: 'voice-other',
      identificationStatus: 'anonymous', text: '資料を送っておきます。' },
  ];
  const tasks = [
    baseTask(randomUUID(), taskTitle, meetingID, {
      ownerNeedsConfirmation: true,
      trail: { reason: 'voiceUnknown', spokenOwner: '私', segmentID: selfSegment, createdAt: referenceNow(-60) },
    }),
  ];
  writeMeetings(database, [baseMeeting(meetingID, title, { transcript, duration: 30 })]);
  seedDocuments(database, { memoraTasks: tasks });

  await openMeeting(app, device, screen, title, identity.bundleId!);
  // The first unnamed voice pair opens the naming sheet by itself, once.
  const later = screen.getByRole('button', { name: 'あとで', exact: true });
  await expect(later).toBeVisible({ timeout: 15_000 });
  await tapControl(later);
  await expect(later).toHaveCount(0, { timeout: 5_000 });

  await tapControl(screen.getByTestId('BackButton').first());
  const row = screen.getByRole('button', { name: new RegExp('^' + escaped(title)) }).first();
  await expect(row).toBeVisible({ timeout: 10_000 });
  await tapControl(row);
  await expect(screen.getByTestId('BackButton').first()).toBeVisible({ timeout: 10_000 });
  await settle(1_600);
  await expect(later).toHaveCount(0);
  const nameButton = screen.getByTestId('meeting.voices.name');
  await expect(nameButton).toBeVisible({ timeout: 10_000 });
  // Opening it by hand still works; choose the first voice as 自分.
  await tapControl(nameButton);
  await expect(later).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText('分からない声', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '自分', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'これで決める', exact: true }));
  await expect(later).toHaveCount(0, { timeout: 10_000 });
  await expect(screen.getByRole('button', { name: `${taskTitle}を完了にする` }).first()).toBeVisible({ timeout: 10_000 });
  const stored = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraTasks';"));
  expect(stored.find((task: any) => task.title === taskTitle).ownedByMe).toBe(true);

  await tapControl(screen.getByTestId('BackButton').first());
  await openTasks(screen);
  await expect(screen.getByText(taskTitle, { exact: true }).first()).toBeVisible({ timeout: 10_000 });
});

test('voice memory needs consent, and this-time-only saves no voice feature', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { identity, container, database } = await freshApp(app, device, screen);
  const title = `見分ける声 ${randomUUID().slice(0, 6)}`;
  const otherTitle = `前の記録 ${randomUUID().slice(0, 6)}`;
  const meetingID = randomUUID();
  const personID = randomUUID();
  const person = { id: personID, name: '佐藤', note: null };
  const transcript = [
    { id: randomUUID(), speaker: '話者1', speakerIsCertain: false, timestamp: 0, endTime: 12,
      speakerID: 'voice-sato', identificationStatus: 'anonymous', text: '来週の金曜までに見積もりを出します。' },
    { id: randomUUID(), speaker: '話者2', speakerIsCertain: false, timestamp: 14, endTime: 17,
      speakerID: 'voice-other', identificationStatus: 'anonymous', text: 'では、確認しておきます。' },
  ];
  const meetings = [
    baseMeeting(meetingID, title, { transcript, duration: 30, participantIDs: [personID] }),
    baseMeeting(randomUUID(), otherTitle, { participantIDs: [personID], createdAt: referenceNow(-86_400) }),
  ];
  writeMeetings(database, meetings);
  seedDocuments(database, { memoraPeople: [person], memoraTasks: [] });

  await openMeeting(app, device, screen, title, identity.bundleId!);
  const later = screen.getByRole('button', { name: 'あとで', exact: true });
  await expect(later).toBeVisible({ timeout: 15_000 });
  await tapControl(screen.getByRole('button', { name: '佐藤', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'これで決める', exact: true }));
  await expect(screen.getByText(/次の録音からも、[\s\S]*?佐藤さんの声を見分けますか/)).toBeVisible({ timeout: 15_000 });
  const learn = screen.getByTestId('voice.memory.learn');
  await expect(learn).toBeDisabled();
  await tapControl(screen.getByTestId('voice.memory.consent'));
  await expect(learn).toBeEnabled();
  await tapControl(screen.getByRole('button', { name: '今回だけ', exact: true }));
  await expect(later).toHaveCount(0, { timeout: 10_000 });
  const knownDir = join(container, 'Library', 'Application Support', 'KnownVoices');
  const profiles = existsSync(knownDir)
    ? readdirSync(knownDir).filter(name => name.endsWith('.encrypted')) : [];
  expect(profiles).toHaveLength(0);
});

test('resting tasks stay out of the list, return with undo, and come back with still doing it', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const oldTime = referenceNow(-3 * 7 * 24 * 3_600);
  const meetingID = randomUUID();
  const title = `古い宿題の会議 ${randomUUID().slice(0, 6)}`;
  const a = 'まだやる宿題';
  const b = '消す宿題';
  const c = '終える宿題';
  const restTrail = (reason: string) => ({ reason, createdAt: oldTime, movedAt: oldTime });
  const tasks = [
    baseTask(randomUUID(), a, meetingID, { ownedByMe: true, trail: restTrail('tookItOn') }),
    baseTask(randomUUID(), b, meetingID, { ownedByMe: true, trail: restTrail('tookItOn') }),
    baseTask(randomUUID(), c, meetingID, { ownedByMe: true, trail: restTrail('tookItOn') }),
  ];
  writeMeetings(database, [baseMeeting(meetingID, title, { createdAt: oldTime })]);
  seedDocuments(database, { memoraTasks: tasks });

  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await openTasks(screen);
  await expect(screen.getByText(a, { exact: true })).toHaveCount(0);
  const restingRow = screen.getByTestId('tasks.resting');
  await scrollToControl(screen, restingRow, { minimumY: 130, maximumY: 760 });
  await tapControl(restingRow);
  await expect(screen.getByText('しばらく動いていない', { exact: true }).last()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText(a, { exact: true })).toBeVisible();

  // Complete and undo stays above the sheet.
  await tapControl(screen.getByRole('button', { name: `${c}は、終わった`, exact: true }));
  const undo = screen.getByRole('button', { name: '元に戻す', exact: true });
  await expect(undo).toBeVisible({ timeout: 4_000 });
  await tapControl(undo);
  await expect(undo).toHaveCount(0, { timeout: 4_000 });
  await expect(screen.getByText(c, { exact: true })).toBeVisible({ timeout: 10_000 });

  // Delete and undo stays above the sheet too.
  await tapControl(screen.getByRole('button', { name: `${b}を消す`, exact: true }));
  await expect(undo).toBeVisible({ timeout: 4_000 });
  await tapControl(undo);
  await expect(undo).toHaveCount(0, { timeout: 4_000 });
  await expect(screen.getByText(b, { exact: true })).toBeVisible({ timeout: 10_000 });

  // "まだやる" moves it back to the ordinary list.
  await tapControl(screen.getByRole('button', { name: `${a}は、まだやる`, exact: true }));
  await expect(screen.getByText(a, { exact: true })).toHaveCount(0, { timeout: 10_000 });
  await expect(screen.getByText(b, { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await expect(screen.getByText(a, { exact: true }).first()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText(b, { exact: true })).toHaveCount(0);
});

test('backup export contains no known voice features', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { identity, container, database } = await freshApp(app, device, screen);
  const title = `バックアップの会議 ${randomUUID().slice(0, 6)}`;
  const meetingID = randomUUID();
  const personID = randomUUID();
  const knownDir = join(container, 'Library', 'Application Support', 'KnownVoices');
  mkdirSync(knownDir, { recursive: true });
  const fakeVoice = join(knownDir, `${randomUUID().toUpperCase()}.encrypted`);
  writeFileSync(fakeVoice, 'KnownVoices embeddingData');
  const versionID = randomUUID();
  const segmentID = randomUUID();
  const coverLine = '公開の日は、試した結果を見て決める';
  const summary = '## 公開の日\n\n公開は、試した結果を見て決めます。';
  const restoredMeeting = baseMeeting(meetingID, title, {
    summary,
    decisions: [coverLine],
    transcript: [{ id: segmentID, speaker: '田中', speakerIsCertain: true, timestamp: 12,
      text: '公開は1月15日の予定でした。1月22日に延ばして、日はいったん決めずに試した結果を見て決めましょう。' }],
    activeSummaryVersionID: versionID,
    summaryVersions: [{
      id: versionID, sourceRecordID: meetingID, templateID: 'market.regular', summaryLength: 'standard',
      displayOrder: 'importance', generatedAt: referenceNow(-3_600), modelInfo: 'バックアップ検証', schemaVersion: 1,
      sections: [{ id: randomUUID(), title: '公開の日', content: '公開は、試した結果を見て決めます。', order: 0, sourceReferences: [] }],
      markdown: summary, keyPoints: [], decisions: [coverLine], openQuestions: [],
      presentation: {
        sceneID: 'market.regular', line: coverLine, note: '5人に使ってもらい、直す量を見てから決める',
        views: [{ kind: 'dateMoved', title: coverLine, topic: '公開の日', items: [
          { value: '1月15日', state: 'before', sourceSegmentID: segmentID, quote: '1月15日の予定' },
          { value: '1月22日', state: 'before', sourceSegmentID: segmentID, quote: '1月22日に延ばして' },
          { value: '未定', state: 'now', sourceSegmentID: segmentID, quote: '日はいったん決めずに' },
        ] }],
        figures: [],
      },
    }],
  });
  writeMeetings(database, [restoredMeeting]);
  seedDocuments(database, {
    memoraPeople: [{ id: personID, name: '佐藤', note: null }],
    memoraTasks: [baseTask(randomUUID(), 'バックアップの宿題', meetingID, { ownedByMe: true })],
  });

  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  const data = screen.getByTestId('settings.category.data').first();
  await expect(data).toBeVisible();
  await tapControl(data);
  await expect(screen.getByText('容量とバックアップ', { exact: true }).last()).toBeVisible();
  const write = screen.getByRole('button', { name: '今すぐ書き出す', exact: true });
  await scrollToControl(screen, write);
  await tapControl(write);
  await expect(screen.getByRole('button', { name: /^(Close|閉じる)$/, visible: true }).first())
    .toBeVisible({ timeout: 60_000 });

  const tmp = join(container, 'tmp');
  const packages = () => readdirSync(tmp).filter(name => name.startsWith('Memora-') && !name.endsWith('.json'));
  await expect.poll(() => packages().length, { timeout: 20_000 }).toBeGreaterThan(0);
  const packagePath = join(tmp, packages().sort().at(-1)!);
  const packageFiles: string[] = [];
  const walk = (folder: string, prefix = '') => {
    for (const entry of readdirSync(folder, { withFileTypes: true })) {
      const relative = prefix ? `${prefix}/${entry.name}` : entry.name;
      if (entry.isDirectory()) walk(join(folder, entry.name), relative);
      else packageFiles.push(relative);
    }
  };
  walk(packagePath);
  expect(packageFiles).toContain('manifest.json');
  expect(packageFiles.some(name => /KnownVoices|\.encrypted$/i.test(name))).toBe(false);
  const manifest = readFileSync(join(packagePath, 'manifest.json'), 'utf8');
  expect(manifest).not.toContain('KnownVoices');
  expect(manifest).not.toContain('embeddingData');
  for (const relative of packageFiles) {
    expect(readFileSync(join(packagePath, relative)).includes('embeddingData')).toBe(false);
  }
  // The feature stays only in the app's protected store, not in the package.
  expect(existsSync(fakeVoice)).toBe(true);
  // Keep a copy before dismissing the share sheet; dismissing removes the
  // temporary export that was handed to the share sheet.
  const restoreFolder = join(container, 'Documents', 'restore-kit');
  rmSync(restoreFolder, { recursive: true, force: true });
  cpSync(packagePath, restoreFolder, { recursive: true });
  await tapControl(screen.getByRole('button', { name: /^(Close|閉じる)$/, visible: true }).first());

  // Restore the exported package into an empty app; the records come back,
  // while the voice feature stays outside every backup.
  await device.closeApp();
  for (const suffix of ['', '-wal', '-shm']) {
    const file = `${database}${suffix}`;
    if (existsSync(file)) rmSync(file);
  }
  await device.openApp(identity.bundleId!, { relaunch: true, launchArguments: ['-MEMORA_RESTORE_FIXTURE', 'restore-kit'] });
  await expect(screen.getByLabel('メニュー').first()).toBeVisible({ timeout: 15_000 });
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  const restoreData = screen.getByTestId('settings.category.data').first();
  await scrollToControl(screen, restoreData);
  await tapControl(restoreData);
  await expect(screen.getByText('バックアップから復元しました。', { exact: true })).toBeVisible({ timeout: 20_000 });
  expect(readMeetings(database)?.some((meeting: any) => meeting.title === title)).toBe(true);
  const restored = readMeetings(database)?.find((meeting: any) => meeting.title === title);
  expect(restored.summaryVersions[0].presentation.line).toBe(coverLine);
  expect(restored.summaryVersions[0].presentation.views[0].kind).toBe('dateMoved');
  expect(JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraTasks';"))
    .some((task: any) => task.title === 'バックアップの宿題')).toBe(true);
  expect(existsSync(fakeVoice)).toBe(true);
  // The restored note shows the same cover sentence and picture.
  await device.closeApp();
  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');
  const restoredRow = screen.getByRole('button', { name: new RegExp('^' + escaped(title)) }).first();
  await expect(restoredRow).toBeVisible({ timeout: 20_000 });
  await tapControl(restoredRow);
  await expect(screen.getByText(coverLine, { exact: true }).first()).toBeVisible();
  await expect(screen.getByLabel(/^公開の日は、試した結果を見て決める。1月15日から1月22日から未定/).first())
    .toBeVisible();
});
