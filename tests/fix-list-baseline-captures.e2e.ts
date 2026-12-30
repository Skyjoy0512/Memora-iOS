import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { join } from 'node:path';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { appDataContainer, sql, writeMeetings } from './sqlite-fixture-helpers';
import { launchMemora, openSettingsGallery, openTasks, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';
import { captureTitled } from './visual-capture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 500) => new Promise<void>(resolve => { setTimeout(resolve, ms); });
const referenceNow = (offsetSeconds = 0) => Date.now() / 1000 - 978_307_200 + offsetSeconds;
const hexJson = (value: unknown) => Buffer.from(JSON.stringify(value)).toString('hex');
const segment = (text: string, speaker = '話者1', offset = 0) => ({
  id: randomUUID(), speaker, speakerIsCertain: true, timestamp: offset, text,
});

async function captureBoth(app: any, device: any, screen: any, name: string) {
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(650);
    expect(await captureTitled(app, screen, `${name}-${appearance}`)).toBe(true);
  }
  await device.setAppearance('light');
  await settle(350);
}

async function freshContainer(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  const container = appDataContainer(identity.bundleId!);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  await device.closeApp();
  return { bundleId: identity.bundleId!, container, database };
}

function seedDocuments(database: string, documents: Record<string, unknown>) {
  const statements = Object.entries(documents).map(([key, value]) =>
    `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('${key}',X'${hexJson(value)}',0);`);
  if (statements.length) sql(database, statements.join(' '));
}

async function openFixture(app: any, device: any, screen: any, bundleId: string, args: string[] = []) {
  await device.openApp(bundleId, { relaunch: true, launchArguments: args });
  await requireRootMenu(app, screen);
}

function baseMeeting(id: string, title: string, overrides: Record<string, unknown> = {}) {
  return {
    id, title, createdAt: referenceNow(-600), duration: 2_880, source: 'recording', status: { ready: {} },
    summary: '## 会議の概要\n公開の日は、5人に試してもらった結果を見て決める。予算は案が2つそろってから、次の会議で話す。',
    keyPoints: [], decisions: [], openQuestions: [], transcript: [],
    ...overrides,
  };
}

function seedCalendarOwner(database: string) {
  const meetingID = randomUUID();
  writeMeetings(database, [baseMeeting(meetingID, '製品会議', {
    createdAt: referenceNow(-3_600), duration: 2_880, spaceID: null,
  })]);
  seedDocuments(database, {
    memoraTasks: [{ id: randomUUID(), title: '予算の案を2つ作る', meetingID, detail: '', isCompleted: false, ownedByMe: true }],
  });
}

function seedListFixture(database: string) {
  const folderID = randomUUID();
  const space = {
    id: folderID, name: '製品', symbol: 'folder.folder', tone: 'suna', isFavorite: false,
    sortOrder: 0, includesSubfoldersInAI: true, createdAt: referenceNow(-7200), updatedAt: referenceNow(-7200),
  };
  const relatedID = randomUUID();
  const relation = randomUUID();
  const meetings = [
    baseMeeting(randomUUID(), '製品会議', { spaceID: folderID, createdAt: referenceNow(-600), duration: 2_880 }),
    baseMeeting(randomUUID(), '佐藤さんと1対1', {
      spaceID: relation, createdAt: referenceNow(-86_400), duration: 1_860,
      summary: '## 会議の概要\n採用の面接は1月第2週から始める。候補は3人で、質問の一覧は自分が作る。',
    }),
    baseMeeting(randomUUID(), '店舗の打ち合わせ', {
      spaceID: relatedID, createdAt: referenceNow(-172_800), duration: 3_360,
      summary: '## 会議の概要\n看板の位置を入口の左に変える。工事は1/20から3日間で、その間も店は開ける。',
    }),
  ];
  writeMeetings(database, meetings);
  const tasks = Array.from({ length: 12 }, (_, index) => ({
    id: randomUUID(), title: `やること ${index + 1}`, meetingID: null, detail: '', isCompleted: false,
    ownedByMe: true, dueDate: referenceNow((index + 1) * 86_400),
  }));
  seedDocuments(database, { memoraSpaces: [space, { ...space, id: relation, name: '採用', tone: 'sora' }, { ...space, id: relatedID, name: '店舗', tone: 'ha' }], memoraTasks: tasks });
  return folderID;
}

test('fix list captures: list, calendar states, selection, sidebar, Ask AI, tasks and AX list', { timeout: 900_000 }, async ({ app, device, screen }) => {
  { // List, selection and sidebar.
    const { bundleId, database } = await freshContainer(app, device, screen);
    seedListFixture(database);
    await openFixture(app, device, screen, bundleId, ['-memora.journal.recapTimeMinutes', '1439', '-memora.home.calendarConnectDismissed', 'YES', '-memora.backup.homeReminderDismissedUntil', '2000000000']);
    await tapTab(screen, 'ホーム');
    await expect(screen.getByText('製品会議', { exact: true }).first()).toBeVisible({ timeout: 15_000 }).catch(() => {});
    await settle(500);
    await captureBoth(app, device, screen, 'qa-fix-list-home');

    // Right swipe select and continue selection to two rows.
    const first = screen.getByRole('button', { name: /^製品会議/ }).first();
    const box = await first.boundingBox();
    if (!box) throw new Error('Missing home row');
    await screen.swipe({ from: { x: box.x + 36, y: box.y + box.height / 2 }, to: { x: box.x + 220, y: box.y + box.height / 2 }, duration: 350 });
    await tapControl(screen.getByRole('button', { name: '選ぶ', exact: true }).first());
    const second = screen.getByRole('button', { name: /^佐藤さんと1対1/ }).first();
    await tapControl(second);
    await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();
    await settle(400);
    await captureBoth(app, device, screen, 'qa-fix-select');
    await tapControl(screen.getByRole('button', { name: '選択を終了', exact: true }).first());

    await tapControl(screen.getByLabel('メニュー').first());
    await settle(450);
    await captureBoth(app, device, screen, 'qa-sidebar');
    await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first()).catch(() => {});
  }

  { // Empty Tasks and scrolled tasks.
    const { bundleId, database } = await freshContainer(app, device, screen);
    await openFixture(app, device, screen, bundleId);
    await openTasks(screen);
    await expect(screen.getByText('タスクはまだありません', { exact: true })).toBeVisible();
    await captureBoth(app, device, screen, 'qa-tasks-empty');
    await device.closeApp();
    seedDocuments(database, { memoraTasks: Array.from({ length: 12 }, (_, index) => ({
      id: randomUUID(), title: `やること ${index + 1}`, meetingID: null, detail: '', isCompleted: false,
      ownedByMe: true, dueDate: referenceNow((index + 1) * 86_400),
    })) });
    await openFixture(app, device, screen, bundleId);
    await openTasks(screen);
    await screen.swipe({ from: { x: 220, y: 700 }, to: { x: 220, y: 380 }, duration: 450 });
    await settle(400);
    await captureBoth(app, device, screen, 'qa-fix-tasks-scrolled');
  }

  { // Ask AI empty start.
    const { bundleId } = await freshContainer(app, device, screen);
    await openFixture(app, device, screen, bundleId);
    await tapTab(screen, 'Ask AI');
    await expect(screen.getByRole('button', { name: '記録からタスク候補を作る', exact: true })).toBeVisible({ timeout: 15_000 });
    await settle(500);
    await captureBoth(app, device, screen, 'qa-ask-empty');
  }

  for (const state of ['calendar-next', 'calendar-ended', 'calendar-free', 'calendar-off']) {
    const { bundleId, database } = await freshContainer(app, device, screen);
    seedCalendarOwner(database);
    await openFixture(app, device, screen, bundleId, ['-MEMORA_UI_PREVIEW', state, '-memora.journal.recapTimeMinutes', '1439', '-memora.home.calendarConnectDismissed', 'YES', '-memora.backup.homeReminderDismissedUntil', '2000000000']);
    await settle(1_400);
    await captureBoth(app, device, screen, `qa-fix-${state}`);
  }

});

test('fix list captures: largest Dynamic Type list and waiting state', { timeout: 600_000 }, async ({ app, device, screen }) => {
    const udid = process.env.MEMORA_E2E_SIMULATOR;
    if (!udid) throw new Error('MEMORA_E2E_SIMULATOR is required');
    const size = (...args: string[]) => execFileSync('xcrun', ['simctl', 'ui', udid, 'content_size', ...args], { encoding: 'utf8' }).trim();
    const previous = size();
    try {
      const { bundleId, database } = await freshContainer(app, device, screen);
      seedListFixture(database);
      size('accessibility-extra-extra-extra-large');
      await openFixture(app, device, screen, bundleId, ['-memora.journal.recapTimeMinutes', '1439', '-memora.home.calendarConnectDismissed', 'YES', '-memora.backup.homeReminderDismissedUntil', '2000000000']);
      await tapTab(screen, 'ホーム');
      await settle(600);
      await captureBoth(app, device, screen, 'qa-fix-ax-list-home');
      const { bundleId: waitBundle, database: waitDB } = await freshContainer(app, device, screen);
      writeMeetings(waitDB, [baseMeeting(randomUUID(), '要約前の確認', {
        status: { waitingForSummary: {} }, summary: '', transcript: [segment('要約前でも読める文字起こしです。')],
      })]);
      await openFixture(app, device, screen, waitBundle);
      await tapTab(screen, 'ホーム');
      await tapControl(screen.getByRole('button', { name: /^要約前の確認/ }).first());
      await settle(700);
      await captureBoth(app, device, screen, 'qa-fix-ax-waiting-summary');
    } finally {
      size(previous);
      await device.setAppearance('light');
    }
});

test('fix list captures: person overview and waiting/states', { timeout: 600_000 }, async ({ app, device, screen }) => {
  { // Person collapsed and inline open.
    const { bundleId, database } = await freshContainer(app, device, screen);
    const personID = randomUUID();
    writeMeetings(database, [baseMeeting(randomUUID(), '佐藤さんとの定例', {
      participantIDs: [personID],
      summary: '## 会議の概要\n製品の担当です。公開の日は、5人に試してもらった結果を見て決める。予算は次の会議で話す。12/16は公開を1/22に延ばす相談、今日は試す5人を選ぶと引き受けました。',
    })]);
    seedDocuments(database, {
      memoraPeople: [{ id: personID, name: '佐藤', note: null }],
      memoraTasks: [],
    });
    await openFixture(app, device, screen, bundleId);
    await tapControl(screen.getByLabel('メニュー').first());
    await tapControl(screen.getByRole('button', { name: '人物', exact: true }));
    await tapControl(screen.getByRole('button', { name: /^佐藤/ }).first());
    await expect(screen.getByRole('button', { name: /直近のノートから/ }).first()).toBeVisible({ timeout: 15_000 });
    await captureBoth(app, device, screen, 'qa-fix-person-collapsed');
    await tapControl(screen.getByRole('button', { name: /直近のノートから/ }).first());
    await expect(screen.getByText('もとになったノート', { exact: true })).toBeVisible();
    await settle(350);
    await captureBoth(app, device, screen, 'qa-fix-person-open');
  }

  { // Waiting / stopped states.
    const { bundleId, database } = await freshContainer(app, device, screen);
    const meetings = [
      baseMeeting(randomUUID(), '要約前の確認', {
        status: { waitingForSummary: {} }, summary: '', transcript: [segment('要約前でも読める文字起こしです。')],
        createdAt: referenceNow(-300),
      }),
      baseMeeting(randomUUID(), '文字起こし前の確認', {
        status: { waitingForTranscription: {} }, summary: '', transcript: [], createdAt: referenceNow(-600),
      }),
      baseMeeting(randomUUID(), '文字起こし中の確認', {
        status: { transcribing: { _0: 0.35 } }, summary: '',
        transcript: [segment('文字起こし中の抜粋です。')], createdAt: referenceNow(-900),
      }),
      baseMeeting(randomUUID(), '要約停止の確認', {
        status: { failed: { _0: '要約を作り直せませんでした' } },
        transcript: [segment('止まっても残る文字起こしです。')], createdAt: referenceNow(-1_200),
      }),
    ];
    writeMeetings(database, meetings);
    seedDocuments(database, { memoraTasks: [] });
    await openFixture(app, device, screen, bundleId);
    await tapTab(screen, 'ホーム');
    const cases: [string, string, string][] = [
      ['要約前の確認', '要約前', 'qa-fix-waiting-summary-ready'],
      ['文字起こし前の確認', '文字起こし前', 'qa-fix-waiting-transcript-ready'],
      ['文字起こし中の確認', '文字起こし中', 'qa-fix-waiting-transcribing'],
      ['要約停止の確認', '要約が止まりました', 'qa-fix-waiting-stopped'],
    ];
    for (const [title, marker, name] of cases) {
      const row = screen.getByRole('button', { name: new RegExp('^' + title) }).first();
      await scrollToControl(screen, row);
      await tapControl(row);
      await expect(screen.getByText(marker, { exact: true }).first()).toBeVisible({ timeout: 15_000 });
      await settle(500);
      await captureBoth(app, device, screen, name);
      await tapControl(screen.getByTestId('BackButton').first());
    }
  }
});

test('fix list captures: question cards under note, Ask AI and folder chat', { timeout: 600_000 }, async ({ app, device, screen }) => {
  const { bundleId, database } = await freshContainer(app, device, screen);
  const folderID = randomUUID();
  const readyTitle = '質問カードの確認';
  writeMeetings(database, [
    baseMeeting(randomUUID(), readyTitle, {
      spaceID: folderID, duration: 2_880,
      summary: '## 会議の概要\n公開の日は、5人に試してもらった結果を見て決める。予算は案が2つそろってから、次の会議で話す。',
      decisions: ['公開日の告知は次回に決める'],
      openQuestions: ['予算の案はどちらを先に試すか'],
      transcript: [segment('公開の日は、5人に試してもらった結果を見て決めます。')],
    }),
  ]);
  seedDocuments(database, {
    memoraSpaces: [{
      id: folderID, name: '製品', symbol: 'folder.folder', tone: 'sora', isFavorite: false,
      sortOrder: 0, includesSubfoldersInAI: true, createdAt: referenceNow(-7200), updatedAt: referenceNow(-7200),
    }],
    memoraTasks: [],
  });
  await openFixture(app, device, screen, bundleId);
  await tapTab(screen, 'ホーム');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + readyTitle) }).first());
  await expect(screen.getByText('Memoraに聞く', { exact: true }).first()).toBeVisible({ timeout: 15_000 });
  await scrollToControl(screen, screen.getByTestId('summary.question.0'));
  await settle(400);
  await captureBoth(app, device, screen, 'qa-fix-questions-note');
  await tapControl(screen.getByTestId('BackButton').first());

  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: /^製品、/ }).first());
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }).last());
  await expect(screen.getByText('Memoraに聞く', { exact: true }).first()).toBeVisible({ timeout: 15_000 });
  await settle(500);
  await captureBoth(app, device, screen, 'qa-fix-questions-folder');
});

test('fix list captures: twelve pairing states in light and dark', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await openSettingsGallery(screen);
  const entry = screen.getByRole('button', { name: '外部レコーダーの状態（表示確認）', exact: true });
  await scrollToControl(screen, entry);
  await tapControl(entry);

  const states: [string, string, string][] = [
    ['準備中', 'Bluetoothの準備をしています', 'qa-fix-pair-ready'],
    ['探している', '録音機を探しています', 'qa-fix-pair-search'],
    ['1台見つかった', 'Omiが見つかりました', 'qa-fix-pair-found'],
    ['3台見つかった', '3台見つかりました', 'qa-fix-pair-many'],
    ['つないでいる', 'Omiとつないでいます', 'qa-fix-pair-connecting'],
    ['つながった', 'つながりました', 'qa-fix-pair-done'],
    ['見つからない', '録音機が見つかりません', 'qa-fix-pair-none'],
    ['つながらない', 'つながりませんでした', 'qa-fix-pair-fail'],
    ['Bluetoothオフ', 'Bluetoothがオフです', 'qa-fix-pair-off'],
    ['許可がない', 'Bluetoothの許可が必要です', 'qa-fix-pair-locked'],
    ['途中で切れた', 'Omiとの接続が切れました', 'qa-fix-pair-lost'],
    ['電池が少ない', 'Omiの電池が少なくなっています', 'qa-fix-pair-battery'],
  ];
  for (const [button, marker, name] of states) {
    await tapControl(screen.getByRole('button', { name: button, exact: true }));
    await expect(screen.getByText(marker, { exact: true }).last()).toBeVisible({ timeout: 10_000 });
    await settle(450);
    await captureBoth(app, device, screen, name);
    if (button === 'つながった') {
      await tapControl(screen.getByRole('button', { name: '完了', exact: true }));
    } else {
      const back = screen.getByRole('button', { name: '戻る', exact: true }).first();
      if (await back.isVisible().catch(() => false)) {
        await tapControl(back);
        if (await screen.getByTestId('device.select.omi').isVisible().catch(() => false)) {
          await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());
        }
      } else {
        await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());
      }
    }
    await expect(screen.getByRole('button', { name: button, exact: true })).toBeVisible({ timeout: 10_000 });
  }
});
