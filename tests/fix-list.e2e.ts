import { randomUUID } from 'node:crypto';
import { join } from 'node:path';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { appDataContainer, sql, writeMeetings } from './sqlite-fixture-helpers';
import { launchMemora, openSettingsGallery, openTasks, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 350) => new Promise<void>(resolve => { setTimeout(resolve, ms); });
const escaped = (value: string) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const referenceNow = (offsetSeconds = 0) => Date.now() / 1000 - 978307200 + offsetSeconds;
const hexJson = (value: unknown) => Buffer.from(JSON.stringify(value)).toString('hex');
const segment = (text: string) => ({ id: randomUUID(), speaker: '話者1', speakerIsCertain: true, timestamp: 0, text });

function seedDocuments(database: string, documents: Record<string, unknown>) {
  const statements = Object.entries(documents).map(([key, value]) =>
    `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('${key}',X'${hexJson(value)}',0);`);
  if (statements.length) sql(database, statements.join(' '));
}

function baseMeeting(id: string, title: string, overrides: Record<string, unknown> = {}) {
  return {
    id, title, createdAt: referenceNow(-3_600), duration: 2_880, source: 'recording',
    status: { ready: {} }, summary: '## 会議の概要\n公開の日は、5人に試してもらった結果を見て決める。予算は案が2つそろってから、次の会議で話す。',
    keyPoints: [], decisions: [], openQuestions: [], transcript: [],
    ...overrides,
  };
}


function baseTask(id: string, title: string, meetingID: string, overrides: Record<string, unknown> = {}) {
  return { id, title, meetingID, detail: '', isCompleted: false, ...overrides };
}

async function freshApp(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  const container = appDataContainer(identity.bundleId!);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  await device.closeApp();
  return { identity, container, database };
}

const dateKey = (date: Date) => {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}${m}${d}`;
};

test('fix list: note rows use dated titles, status chips, previews and date/base search', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const folderID = randomUUID();
  const space = { id: folderID, name: '製品', symbol: 'folder.folder', tone: 'suna', isFavorite: false, sortOrder: 0, includesSubfoldersInAI: true, createdAt: referenceNow(-7200), updatedAt: referenceNow(-7200) };
  const now = new Date();
  const day = (offset: number) => new Date(now.getFullYear(), now.getMonth(), now.getDate() + offset, 10, 0);
  const apple = (date: Date) => date.getTime() / 1000 - 978307200;
  const readyDate = day(0);
  const waitingDate = day(-1);
  const failedDate = day(-2);
  const ready = baseMeeting(randomUUID(), '製品会議', { spaceID: folderID, createdAt: apple(readyDate), duration: 2_880 });
  const waiting = baseMeeting(randomUUID(), '新しい録音', {
    spaceID: folderID, createdAt: apple(waitingDate), duration: 30,
    status: { waitingForSummary: {} }, summary: '', transcript: [segment('話した内容です。')],
  });
  const failed = baseMeeting(randomUUID(), '来期の予算', {
    spaceID: folderID, createdAt: apple(failedDate), duration: 3_600,
    status: { failed: { _0: '要約を作り直せませんでした' } },
    transcript: [segment('前の文字起こしは残っています。')],
  });
  writeMeetings(database, [ready, waiting, failed]);
  seedDocuments(database, { memoraSpaces: [space], memoraTasks: [] });
  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');

  const prefix = dateKey(readyDate);
  await expect(screen.getByText(`${prefix}_製品会議`, { exact: true }).first()).toBeVisible({ timeout: 20_000 });
  await expect(screen.getByText(/ · 48分/).first()).toBeVisible();
  await expect(screen.getByText('要約済み', { exact: true }).first()).toBeVisible();
  await expect(screen.getByText('製品', { exact: true }).first()).toBeVisible();
  await expect(screen.getByText(/公開の日は、5人に試してもらった結果を見て決める/).first()).toBeVisible();
  const waitingPrefix = dateKey(waitingDate);
  await expect(screen.getByText(`${waitingPrefix}_新しい録音`, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText('要約前', { exact: true }).first()).toBeVisible();
  const failedPrefix = dateKey(failedDate);
  await expect(screen.getByText(`${failedPrefix}_来期の予算`, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText('要約が止まりました', { exact: true }).first()).toBeVisible();

  // Search matches the date prefix and the base title.
  await tapControl(screen.getByRole('button', { name: 'ノートを検索', exact: true }));
  const search = screen.getByTestId('collection.search.input');
  await expect(search).toBeVisible();
  await search.fill(prefix);
  await search.press('Enter');
  await expect(screen.getByText(`${prefix}_製品会議`, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText(`${waitingPrefix}_新しい録音`, { exact: true }).first()).toHaveCount(0);
  await search.fill('新しい録音');
  await search.press('Enter');
  await expect(screen.getByText(`${waitingPrefix}_新しい録音`, { exact: true }).first()).toBeVisible();
});

test('fix list: right swipe selects notes, bottom actions and batch delete confirm with undo', { timeout: 420_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const titles = [`選択テストA ${randomUUID().slice(0, 5)}`, `選択テストB ${randomUUID().slice(0, 5)}`, `選択テストC ${randomUUID().slice(0, 5)}`];
  writeMeetings(database, titles.map((title, index) => baseMeeting(randomUUID(), title, { createdAt: referenceNow(-600 * (index + 1)) })));
  seedDocuments(database, { memoraTasks: [] });
  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');

  const row = screen.getByRole('button', { name: new RegExp('^' + escaped(titles[0])) }).first();
  await expect(row).toBeVisible({ timeout: 20_000 });
  const box = await row.boundingBox();
  if (!box) throw new Error('Missing note row bounds');
  await screen.swipe({ from: { x: box.x + 36, y: box.y + box.height / 2 }, to: { x: box.x + 220, y: box.y + box.height / 2 }, duration: 350 });
  const choose = screen.getByRole('button', { name: '選ぶ', exact: true }).first();
  await expect(choose).toBeVisible({ timeout: 5_000 });
  await tapControl(choose);
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible({ timeout: 10_000 });
  for (const action of ['移す', '共有', 'Memoraに聞く', '消す']) {
    await expect(screen.getByRole('button', { name: action, exact: true }).first()).toBeVisible();
  }
  const second = screen.getByRole('button', { name: new RegExp('^' + escaped(titles[1])) }).first();
  await tapControl(second);
  await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '消す', exact: true }).first());
  await expect(screen.getByText('2件のノートを削除しますか？', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }).last());
  const undo = screen.getByRole('button', { name: '元に戻す', exact: true });
  await expect(undo).toBeVisible({ timeout: 5_000 });
  await tapControl(undo);
  await expect(screen.getByRole('button', { name: new RegExp('^' + escaped(titles[0])) }).first()).toBeVisible({ timeout: 10_000 });

  // Long press also offers 選ぶ, and left swipe deletes with undo.
  const again = screen.getByRole('button', { name: new RegExp('^' + escaped(titles[0])) }).first();
  await again.longPress({ duration: 800 });
  await expect(screen.getByRole('button', { name: '選ぶ', exact: true }).last()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '選ぶ', exact: true }).last());
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '選択を終了', exact: true }).first());
  const box2 = await again.boundingBox();
  if (!box2) throw new Error('Missing note row bounds');
  await screen.swipe({ from: { x: box2.x + box2.width - 24, y: box2.y + box2.height / 2 }, to: { x: box2.x + 40, y: box2.y + box2.height / 2 }, duration: 350 });
  const del = screen.getByRole('button', { name: '削除', exact: true }).first();
  if (await del.isVisible().catch(() => false)) await tapControl(del);
  await expect(screen.getByRole('button', { name: '元に戻す', exact: true })).toBeVisible({ timeout: 5_000 });
  await tapControl(screen.getByRole('button', { name: '元に戻す', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + escaped(titles[0])) }).first()).toBeVisible({ timeout: 10_000 });

  // The Library's all-files list uses the same right-select and left-delete actions.
  await tapTab(screen, 'ライブラリ');
  const allFiles = screen.getByRole('button', { name: /^すべてのファイル/ }).first();
  await expect(allFiles).toBeVisible({ timeout: 15_000 });
  await tapControl(allFiles);
  const libraryFirst = screen.getByRole('button', { name: new RegExp('^' + escaped(titles[0])) }).first();
  await expect(libraryFirst).toBeVisible({ timeout: 15_000 });
  const libraryBox = await libraryFirst.boundingBox();
  if (!libraryBox) throw new Error('Missing library note row bounds');
  await screen.swipe({ from: { x: libraryBox.x + 36, y: libraryBox.y + libraryBox.height / 2 }, to: { x: libraryBox.x + 220, y: libraryBox.y + libraryBox.height / 2 }, duration: 350 });
  const libraryChoose = screen.getByRole('button', { name: '選ぶ', exact: true }).first();
  await expect(libraryChoose).toBeVisible({ timeout: 5_000 });
  await tapControl(libraryChoose);
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible({ timeout: 10_000 });
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + escaped(titles[1])) }).first());
  await expect(screen.getByText('2件を選択', { exact: true }).first()).toBeVisible({ timeout: 10_000 });
  await tapControl(screen.getByRole('button', { name: '消す', exact: true }).first());
  await expect(screen.getByText('2件のノートを削除しますか？', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }).last());
  const libraryUndo = screen.getByRole('button', { name: '元に戻す', exact: true });
  await expect(libraryUndo).toBeVisible({ timeout: 5_000 });
  await tapControl(libraryUndo);
  await expect(screen.getByRole('button', { name: new RegExp('^' + escaped(titles[0])) }).first()).toBeVisible({ timeout: 10_000 });
  const libraryThird = screen.getByRole('button', { name: new RegExp('^' + escaped(titles[2])) }).first();
  await expect(libraryThird).toBeVisible({ timeout: 10_000 });
  const libraryThirdBox = await libraryThird.boundingBox();
  if (!libraryThirdBox) throw new Error('Missing third library note row bounds');
  await screen.swipe({ from: { x: libraryThirdBox.x + libraryThirdBox.width - 24, y: libraryThirdBox.y + libraryThirdBox.height / 2 }, to: { x: libraryThirdBox.x + 40, y: libraryThirdBox.y + libraryThirdBox.height / 2 }, duration: 350 });
  const libraryDelete = screen.getByRole('button', { name: '削除', exact: true }).first();
  await expect(libraryDelete).toBeVisible({ timeout: 5_000 });
  await tapControl(libraryDelete);
  const librarySingleUndo = screen.getByRole('button', { name: '元に戻す', exact: true });
  await expect(librarySingleUndo).toBeVisible({ timeout: 5_000 });
  await tapControl(librarySingleUndo);
  await expect(screen.getByRole('button', { name: new RegExp('^' + escaped(titles[2])) }).first()).toBeVisible({ timeout: 10_000 });

  // Tapping an open row closes it instead of opening the note.
  const closeRow = screen.getByRole('button', { name: new RegExp('^' + escaped(titles[0])) }).first();
  const closeBox = await closeRow.boundingBox();
  if (!closeBox) throw new Error('Missing row to close');
  await screen.swipe({ from: { x: closeBox.x + 36, y: closeBox.y + closeBox.height / 2 }, to: { x: closeBox.x + 180, y: closeBox.y + closeBox.height / 2 }, duration: 350 });
  await expect(screen.getByRole('button', { name: '選ぶ', exact: true }).first()).toBeVisible({ timeout: 5_000 });
  await tapControl(closeRow);
  await expect(screen.getByRole('button', { name: '選ぶ', exact: true })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: 'ファイルを検索', exact: true }).first()).toBeVisible();

  // A sideways pull that turns into a vertical scroll returns to its resting place.
  const beforeScroll = await closeRow.boundingBox();
  if (!beforeScroll) throw new Error('Missing row before diagonal swipe');
  await screen.swipe({
    from: { x: beforeScroll.x + 120, y: beforeScroll.y + beforeScroll.height / 2 },
    to: { x: beforeScroll.x + 90, y: beforeScroll.y + beforeScroll.height / 2 + 110 },
    duration: 500,
  });
  await settle(500);
  await expect(screen.getByRole('button', { name: '選ぶ', exact: true })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '削除', exact: true })).toHaveCount(0);
  const afterScroll = await screen.getByRole('button', { name: new RegExp('^' + escaped(titles[0])) }).first().boundingBox();
  if (!afterScroll) throw new Error('Row disappeared after diagonal swipe');
  expect(Math.abs(afterScroll.x - beforeScroll.x)).toBeLessThanOrEqual(1.5);
});

test('fix list: finish checks for own task overflow, stop reason and dated titles', { timeout: 480_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const suffix = randomUUID().slice(0, 5);
  const tasksTitle = `宿題4件 ${suffix}`;
  const stoppedTitle = `停止理由 ${suffix}`;
  const ambiguousTitle = '1-1 佐藤さん';
  const datedTitle = '04-08_定例';
  const now = new Date();
  const day = (offset: number) => new Date(now.getFullYear(), now.getMonth(), now.getDate() + offset, 10, 0);
  const apple = (date: Date) => date.getTime() / 1000 - 978307200;
  const tasksID = randomUUID();
  const stoppedID = randomUUID();
  const todayKey = dateKey(day(0));
  const april = new Date(day(0).getFullYear(), 3, 8);
  const datedYear = april <= day(0) ? day(0).getFullYear() : day(0).getFullYear() - 1;
  const tasks = [1, 2, 3, 4].map((index) =>
    baseTask(randomUUID(), `宿題${index}`, tasksID, {
      ownedByMe: true, trail: { reason: 'tookItOn', createdAt: referenceNow(-60) },
    }));
  writeMeetings(database, [
    baseMeeting(tasksID, tasksTitle, { createdAt: apple(day(0)), summary: '## 会議の概要\n宿題を4つに分けました。' }),
    baseMeeting(stoppedID, stoppedTitle, {
      createdAt: apple(day(-1)), status: { failed: { _0: '通信がつながりませんでした' } },
      summary: '', transcript: [segment('止まっても残る文字起こしです。')],
    }),
    baseMeeting(randomUUID(), ambiguousTitle, { createdAt: apple(day(0)) }),
    baseMeeting(randomUUID(), datedTitle, { createdAt: apple(day(0)) }),
  ]);
  seedDocuments(database, { memoraTasks: tasks });
  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');

  // A name that looks like a date but is not one keeps its name after today's date.
  await expect(screen.getByText(`${todayKey}_${ambiguousTitle}`, { exact: true }).first()).toBeVisible({ timeout: 20_000 });
  await expect(screen.getByText(`${datedYear}0408_定例`, { exact: true }).first()).toBeVisible();

  // The stopped summary explains why before what remains.
  const stoppedRow = screen.getByRole('button', { name: new RegExp('^' + escaped(stoppedTitle)) }).first();
  await scrollToControl(screen, stoppedRow, { minimumY: 130, maximumY: 760 });
  await tapControl(stoppedRow);
  await expect(screen.getByText('要約が止まりました', { exact: true }).first()).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByText(/通信がつながりませんでした/).first()).toBeVisible();
  await expect(screen.getByText(/文字起こしは残っています/).first()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());

  // Three own tasks sit in the strip; the fourth appears under 次にすること.
  const tasksRow = screen.getByRole('button', { name: new RegExp('^' + escaped(tasksTitle)) }).first();
  await scrollToControl(screen, tasksRow, { minimumY: 130, maximumY: 760 });
  await tapControl(tasksRow);
  await expect(screen.getByText('自分の宿題は4つ', { exact: true })).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByText('ほか1つは「次にすること」にあります', { exact: true })).toBeVisible();
  for (const index of [1, 2, 3]) {
    await expect(screen.getByRole('button', { name: `宿題${index}を完了にする` }).first()).toBeVisible();
  }
  const sectionHeading = screen.getByText('次にすること', { exact: true }).first();
  await scrollToControl(screen, sectionHeading, { minimumY: 130, maximumY: 760 });
  await expect(sectionHeading).toBeVisible();
  const fourthTask = screen.getByRole('button', { name: '宿題4を完了にする' }).first();
  await scrollToControl(screen, fourthTask, { minimumY: 130, maximumY: 760 });
  await expect(fourthTask).toBeVisible();
  await expect(screen.getByText('宿題4', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());

  // Renaming edits the base name and keeps the date the title carried.
  const datedRow = screen.getByRole('button', { name: new RegExp('^' + escaped(datedTitle)) }).first();
  await scrollToControl(screen, datedRow, { minimumY: 130, maximumY: 760 });
  await datedRow.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: '名前を変更', exact: true }).first());
  const nameField = screen.getByPlaceholder('ノート名');
  await expect(nameField).toBeVisible({ timeout: 10_000 });
  await expect(nameField).toHaveValue('定例');
  await nameField.fill('定例改');
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }).first());
  await expect(screen.getByPlaceholder('ノート名')).toHaveCount(0);
  await expect(screen.getByText(`${datedYear}0408_定例改`, { exact: true }).first()).toBeVisible({ timeout: 10_000 });
});

test('fix list: waiting states, Memoraに聞く copy and question cards send through the composer', { timeout: 420_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const folderID = randomUUID();
  const readyTitle = `質問カード ${randomUUID().slice(0, 5)}`;
  const waitingTitle = `要約前ノート ${randomUUID().slice(0, 5)}`;
  const failedTitle = `要約停止ノート ${randomUUID().slice(0, 5)}`;
  const ready = baseMeeting(randomUUID(), readyTitle, {
    createdAt: referenceNow(-900), spaceID: folderID,
    summary: '## 会議の概要\n公開の日は、5人に試してもらった結果を見て決める。予算は案が2つそろってから次の会議で話す。',
    transcript: [segment('公開の日は、5人に試してもらった結果を見て決めます。')],
  });
  const waiting = baseMeeting(randomUUID(), waitingTitle, {
    createdAt: referenceNow(-600), spaceID: folderID, summary: '', status: { waitingForSummary: {} },
    transcript: [segment('要約前でも読める文字起こしです。')],
  });
  const failed = baseMeeting(randomUUID(), failedTitle, {
    createdAt: referenceNow(-1_200), spaceID: folderID, status: { failed: { _0: '要約を作り直せませんでした' } },
    transcript: [segment('止まっても残る文字起こしです。')],
  });
  writeMeetings(database, [ready, waiting, failed]);
  seedDocuments(database, {
    memoraSpaces: [{ id: folderID, name: '製品', symbol: 'folder.folder', tone: 'suna', sortOrder: 0, includesSubfoldersInAI: true, createdAt: referenceNow(-7200), updatedAt: referenceNow(-7200) }],
    memoraTasks: [],
  });
  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');

  // Ready note: shared question pills under the summary and the note composer copy.
  const readyRow = screen.getByRole('button', { name: new RegExp('^' + escaped(readyTitle)) }).first();
  await expect(readyRow).toBeVisible({ timeout: 20_000 });
  await tapControl(readyRow);
  await expect(screen.getByText('Memoraに聞く', { exact: true }).first()).toBeVisible({ timeout: 15_000 });
  const composer = screen.getByTestId('ai.composer.input');
  await expect(composer).toHaveValue('このノートについて聞く');
  await scrollToControl(screen, screen.getByTestId('summary.question.0'));
  await tapControl(screen.getByTestId('summary.question.0'));
  await expect(screen.getByText('Memoraに聞く', { exact: true }).last()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText(/あなた：/).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await tapControl(screen.getByTestId('BackButton').first());

  // Waiting summary note shows the manual 要約前 state and its primary action.
  const waitingRow = screen.getByRole('button', { name: new RegExp('^' + escaped(waitingTitle)) }).first();
  await scrollToControl(screen, waitingRow);
  await tapControl(waitingRow);
  await expect(screen.getByText('要約前', { exact: true }).first()).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByRole('button', { name: '要約する', exact: true }).first()).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toHaveValue('このノートについて聞く');
  await tapControl(screen.getByTestId('BackButton').first());

  // Failed summary note shows the stop state with both readable paths.
  const failedRow = screen.getByRole('button', { name: new RegExp('^' + escaped(failedTitle)) }).first();
  await scrollToControl(screen, failedRow);
  await tapControl(failedRow);
  await expect(screen.getByText('要約が止まりました', { exact: true }).first()).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByRole('button', { name: 'もう一度要約する', exact: true }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: '文字起こしを読む', exact: true }).first()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());

  // Ask AI empty start uses the same pills and Ask AI copy.
  await tapTab(screen, 'Ask AI');
  await expect(screen.getByTestId('ai.composer.input')).toHaveValue('Memoraに聞く');
  await expect(screen.getByRole('button', { name: '記録からタスク候補を作る', exact: true })).toBeVisible();
  await settle(500);
});

test('fix list: sidebar symbol, person overview inline open and empty tasks copy', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const personID = randomUUID();
  const meeting = baseMeeting(randomUUID(), '佐藤さんとの定例', {
    createdAt: referenceNow(-86_400), participantIDs: [personID],
    summary: '## 会議の概要\n製品の担当です。公開の日は、5人に試してもらった結果を見て決める。予算は次の会議で話す。',
  });
  writeMeetings(database, [meeting]);
  seedDocuments(database, {
    memoraPeople: [{ id: personID, name: '佐藤', note: null }],
    memoraSpaces: [], memoraTasks: [],
  });
  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  // Sidebar header keeps the symbol only (no wordmark text child).
  await tapControl(screen.getByLabel('メニュー').first());
  const logo = screen.getByTestId('sidebar.logo');
  await expect(logo).toBeVisible();
  const logoBox = await logo.boundingBox();
  if (!logoBox || logoBox.width > 80) throw new Error('Sidebar logo should be the symbol only');
  await tapControl(screen.getByRole('button', { name: '人物', exact: true }));
  const person = screen.getByRole('button', { name: /^佐藤/ }).first();
  await expect(person).toBeVisible({ timeout: 15_000 });
  await tapControl(person);
  const overview = screen.getByRole('button', { name: /直近のノートから/ }).first();
  await expect(overview).toBeVisible({ timeout: 15_000 });
  await tapControl(overview);
  await expect(screen.getByText('もとになったノート', { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: '戻る', exact: true }).first()).toBeVisible();

  // Empty tasks copy, then the resting-task variant.
  await app.restart();
  await requireRootMenu(app, screen);
  await openTasks(screen);
  await expect(screen.getByText('タスクはまだありません', { exact: true })).toBeVisible();
  await device.closeApp();
  seedDocuments(database, { memoraTasks: [{
    id: randomUUID(), title: 'ずっと前の宿題', meetingID: null, detail: '', isCompleted: false,
    ownedByMe: true, trail: { reason: 'tookItOn', createdAt: referenceNow(-20 * 86_400), movedAt: referenceNow(-20 * 86_400) },
  }] });
  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await openTasks(screen);
  await expect(screen.getByText('今やるタスクはありません', { exact: true })).toBeVisible();
  await expect(screen.getByText('2週間さわっていないものが、下にあります。', { exact: true })).toBeVisible();
});

test('fix list: all twelve pairing states use their drawings, copy and actions', { timeout: 420_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await openSettingsGallery(screen);
  const entry = screen.getByRole('button', { name: '外部レコーダーの状態（表示確認）', exact: true });
  await scrollToControl(screen, entry);
  await tapControl(entry);

  const states: [string, string, string | null][] = [
    ['準備中', 'Bluetoothの準備をしています', null],
    ['探している', '録音機を探しています', 'やめる'],
    ['1台見つかった', 'Omiが見つかりました', 'つなぐ'],
    ['3台見つかった', '3台見つかりました', null],
    ['つないでいる', 'Omiとつないでいます', 'やめる'],
    ['つながった', 'つながりました', '完了'],
    ['見つからない', '録音機が見つかりません', 'もう一度探す'],
    ['つながらない', 'つながりませんでした', 'もう一度つなぐ'],
    ['Bluetoothオフ', 'Bluetoothがオフです', 'もう一度探す'],
    ['許可がない', 'Bluetoothの許可が必要です', '設定を開く'],
    ['途中で切れた', 'Omiとの接続が切れました', 'もう一度つなぐ'],
    ['電池が少ない', 'Omiの電池が少なくなっています', null],
  ];
  for (const [button, title, action] of states) {
    await tapControl(screen.getByRole('button', { name: button, exact: true }));
    await expect(screen.getByText(title, { exact: true }).last()).toBeVisible({ timeout: 10_000 });
    if (action) {
      await expect(screen.getByRole('button', { name: action, exact: true }).first()).toBeVisible();
    }
    if (button === 'つながった') {
      await tapControl(screen.getByRole('button', { name: '完了', exact: true }));
    } else {
      const back = screen.getByRole('button', { name: '戻る', exact: true }).first();
      if (await back.isVisible().catch(() => false)) {
        await tapControl(back);
        const close = screen.getByTestId('device.select.omi');
        if (await close.isVisible().catch(() => false)) {
          await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());
        }
      } else {
        await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());
      }
    }
    await expect(screen.getByRole('button', { name: button, exact: true })).toBeVisible({ timeout: 10_000 });
  }
});

test('fix list: voice memory closes the naming sheet and keeps the two-line title', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const meetingID = randomUUID();
  const title = `声の記憶 ${randomUUID().slice(0, 5)}`;
  const transcript = [
    { id: randomUUID(), speaker: '話者1', speakerIsCertain: false, timestamp: 0, endTime: 14,
      speakerID: 'voice-own', identificationStatus: 'anonymous', text: '自分の声で話しています。' },
    { id: randomUUID(), speaker: '話者2', speakerIsCertain: false, timestamp: 15, endTime: 29,
      speakerID: 'voice-other', identificationStatus: 'anonymous', text: 'もうひとつの声です。' },
  ];
  writeMeetings(database, [baseMeeting(meetingID, title, { transcript, duration: 30 })]);
  seedDocuments(database, { memoraTasks: [] });
  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');
  const row = screen.getByRole('button', { name: new RegExp('^' + escaped(title)) }).first();
  await expect(row).toBeVisible({ timeout: 20_000 });
  await tapControl(row);
  const later = screen.getByRole('button', { name: 'あとで', exact: true });
  await expect(later).toBeVisible({ timeout: 15_000 });
  await tapControl(screen.getByRole('button', { name: '自分', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'これで決める', exact: true }));
  await expect(screen.getByText(/次の録音からも、[\s\S]*自分の声を見分けますか/)).toBeVisible({ timeout: 15_000 });
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(later).toHaveCount(0, { timeout: 10_000 });
  await expect(screen.getByText(/0人の声がありました/)).toHaveCount(0);
});
