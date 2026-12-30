import { randomUUID } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { focusComposer, launchMemora, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';
import { appDataContainer, sql, writeMeetings } from './sqlite-fixture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 350) => new Promise<void>(resolve => { setTimeout(resolve, ms); });
const escaped = (value: string) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const referenceNow = (offsetSeconds = 0) => Date.now() / 1000 - 978307200 + offsetSeconds;

async function relaunch(app: any, device: any, screen: any, launchArguments: string[], knownBundleId?: string) {
  const bundleId = knownBundleId ?? (await device.foregroundApp()).bundleId!;
  await device.closeApp();
  await device.openApp(bundleId, { relaunch: true, launchArguments });
  await requireRootMenu(app, screen);
}

function hexJson(value: unknown) {
  return Buffer.from(JSON.stringify(value)).toString('hex');
}

async function dismissHealthAccessIfNeeded(screen: any) {
  // The HealthKit sheet is a system form whose buttons start below the fold
  // and do not answer accessibility taps. On the 440 pt test phone, scroll it
  // to the end, deny access, then confirm the system note with OK. The caller
  // relaunches afterwards because a system sheet leaves the bridge stale.
  await settle(1200);
  for (let swipe = 0; swipe < 2; swipe += 1) {
    await screen.swipe({ from: { x: 220, y: 760 }, to: { x: 220, y: 360 }, duration: 400 });
    await settle(250);
  }
  await screen.tapAt({ x: 220, y: 830 });
  await settle(900);
  await screen.tapAt({ x: 220, y: 545 });
  await settle(700);
}

async function freshDatabase(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  const container = appDataContainer(identity.bundleId!);
  return { identity, container, database: join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite') };
}

async function seedMeeting(app: any, device: any, screen: any, options: {
  title: string;
  summary?: string;
  transcript?: { speaker: string; text: string }[];
  status?: Record<string, unknown>;
  createdAt?: number;
  tasks?: { title: string; detail?: string; ownedByMe?: boolean }[];
}) {
  const { identity, database } = await freshDatabase(app, device, screen);
  const meetingID = randomUUID();
  const transcript = (options.transcript ?? [{ speaker: '話者1', text: '検証用の文字起こしです。' }]).map((segment, index) => ({
    id: randomUUID(), speaker: segment.speaker, speakerIsCertain: true, timestamp: index * 20, text: segment.text,
  }));
  const meeting = {
    id: meetingID,
    title: options.title,
    createdAt: options.createdAt ?? referenceNow(-90),
    duration: 120,
    source: 'recording',
    status: options.status ?? { ready: {} },
    summary: options.summary ?? '検証用の要約です。担当と期限を確認します。',
    keyPoints: [],
    decisions: [],
    openQuestions: [],
    transcript,
  };
  await device.closeApp();
  writeMeetings(database, [meeting]);
  const tasks = (options.tasks ?? []).map(task => ({
    id: randomUUID(), title: task.title, detail: task.detail ?? '', meetingID,
    isCompleted: false, ownedByMe: task.ownedByMe ?? true,
  }));
  if (tasks.length > 0) {
    sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraTasks',X'${hexJson(tasks)}',0);`);
  }
  return { identity, database, meetingID, meeting, tasks };
}

async function openMeetingFromHome(app: any, device: any, screen: any, title: string, launchArguments: string[] = [], knownBundleId?: string) {
  await relaunch(app, device, screen, launchArguments, knownBundleId);
  await tapTab(screen, 'ホーム');
  const row = screen.getByRole('button', { name: new RegExp('^' + escaped(title)) }).first();
  await expect(row).toBeVisible({ timeout: 20_000 });
  await tapControl(row);
  await expect(screen.getByText(title, { exact: true }).last()).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByTestId('BackButton').first()).toBeVisible();
}

async function openDraftSection(screen: any, title: string) {
  const task = screen.getByText(title, { exact: true }).last();
  await scrollToControl(screen, task, { minimumY: 130, maximumY: 720 });
  await expect(task).toBeVisible();
}

function storedDocuments(database: string): any[] {
  const raw = sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraDocuments';");
  return raw ? JSON.parse(raw) : [];
}

function storedTasks(database: string): any[] {
  const raw = sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraTasks';");
  return raw ? JSON.parse(raw) : [];
}


test('ask AI: keeps a sent question still while the answer grows, then jumps once to the latest point', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await relaunch(app, device, screen, ['-MEMORA_AI_STREAM_FIXTURE', 'slow']);
  await tapTab(screen, 'Ask AI');
  const input = await focusComposer(screen);
  const question = '来週の打ち合わせに向けて、決まったことを整理して。';
  await input.fill(question);
  await expect(input).toHaveValue(question);
  await tapControl(screen.getByTestId('ai.composer.send'));

  const bubble = screen.getByText(new RegExp('^あなた：' + escaped(question))).last();
  await expect(bubble).toBeVisible({ timeout: 10_000 });

  const arrow = screen.getByTestId('conversation.jumpToLatest');
  await expect(arrow).toBeVisible({ timeout: 15_000 });
  // Let the one-time move to the top finish before measuring it.
  await settle(1_200);
  const firstBox = await bubble.boundingBox();
  const arrowBox = await arrow.boundingBox();
  expect(arrowBox?.width ?? 0).toBeGreaterThanOrEqual(46);
  expect(arrowBox?.width ?? 0).toBeLessThanOrEqual(50);
  const composerBox = await screen.getByTestId('ai.composer.input').boundingBox();
  expect((arrowBox?.y ?? 9999) + (arrowBox?.height ?? 0)).toBeLessThanOrEqual((composerBox?.y ?? 0) + 2);

  // The sent question stays where it moved; only the answer continues below.
  await settle(650);
  const growingBox = await bubble.boundingBox();
  expect(Math.abs((growingBox?.y ?? 0) - firstBox!.y)).toBeLessThanOrEqual(1.5);

  // The fixture pauses after its first burst, so the jump can be observed
  // before the rest of the answer arrives below it.
  await settle(700);
  await arrow.tap();
  await expect.poll(async () => await arrow.isVisible().catch(() => false), { timeout: 3_000 }).toBe(false);
  // Let the answer finish off-screen. Without following, the latest line is
  // still below the fixed viewport, so the arrow is offered again.
  await expect(screen.getByRole('button', { name: '回答を停止', exact: true })).not.toBeVisible({ timeout: 30_000 });
  await expect.poll(async () => await arrow.isVisible().catch(() => false), { timeout: 5_000 }).toBe(true);
  await arrow.tap();
  await expect.poll(async () => await arrow.isVisible().catch(() => false), { timeout: 3_000 }).toBe(false);
  await expect(screen.getByText(/確認できた点は以上です/).last()).toBeVisible();
});

test('journal: the now line saves a typed note for the day and reflection answers keep their question', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const { container } = await freshDatabase(app, device, screen);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  await tapTab(screen, 'ジャーナル');
  const start = screen.getByRole('button', { name: 'ジャーナルを始める', exact: true });
  if (await start.isVisible().catch(() => false)) {
    await tapControl(start);
    const back = screen.getByRole('button', { name: '戻る', exact: true }).last();
    await expect(back).toBeVisible();
    await tapControl(back);
  }
  await expect(screen.getByTestId('journal.now.write')).toBeVisible({ timeout: 10_000 });
  await tapControl(screen.getByTestId('journal.now.write'));
  await expect(screen.getByText('今のこと', { exact: true })).toBeVisible();
  const editor = screen.getByLabel('ひとこと');
  await tapControl(screen, editor).catch(() => {});
  const note = `いまの記録 ${Date.now()}`;
  await editor.fill(note);
  await expect(editor).toHaveValue(note);
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByText('今のこと', { exact: true })).not.toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText(note, { exact: true }).last()).toBeVisible({ timeout: 10_000 });
  await expect.poll(() => {
    const entries = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraLifeLogEntries';") || '[]');
    return entries.some((entry: any) => entry.title === note && !entry.promptQuestion);
  }).toBe(true);

  // It is still on today's line after a fresh launch.
  await relaunch(app, device, screen, []);
  await tapTab(screen, 'ジャーナル');
  await expect(screen.getByText(note, { exact: true }).last()).toBeVisible({ timeout: 15_000 });

  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'ふりかえりを開く', exact: true }));
  await expect(screen.getByText('自分に聞く', { exact: true })).toBeVisible({ timeout: 15_000 });
  const question = 'よかったことは？';
  await scrollToControl(screen, screen.getByRole('button', { name: new RegExp('^' + question) }).first(), { minimumY: 130, maximumY: 720 });
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + question) }).first());
  await expect(screen.getByText(question, { exact: true }).last()).toBeVisible();
  const answerField = screen.getByLabel('ひとこと').last();
  await tapControl(screen, answerField).catch(() => {});
  const answer = `今日は落ち着いて進められた ${Date.now()}`;
  await answerField.fill(answer);
  await expect(answerField).toHaveValue(answer);
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }).last());
  await expect(screen.getByRole('button', { name: '保存', exact: true })).toHaveCount(0, { timeout: 10_000 });
  // The sheet dismissal can leave the accessibility bridge showing only the
  // app root for a moment; a small scroll refreshes the visible tree.
  await settle(700);
  await screen.swipe({ from: { x: 220, y: 680 }, to: { x: 220, y: 620 }, duration: 300 });
  await expect(screen.getByText(answer, { exact: true }).last()).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByText(question, { exact: true }).last()).toBeVisible();
  await expect.poll(() => {
    const entries = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraLifeLogEntries';") || '[]');
    return entries.some((entry: any) => entry.title === answer && entry.promptQuestion === question);
  }).toBe(true);
  await expect(screen.getByText('1 / 3', { exact: true })).toBeVisible();

  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).last());
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'ふりかえりを開く', exact: true }));
  await expect(screen.getByText('自分に聞く', { exact: true })).toBeVisible({ timeout: 15_000 });
  await scrollToControl(screen, screen.getByText(answer, { exact: true }).last(), { minimumY: 130, maximumY: 760 });
  await expect(screen.getByText(answer, { exact: true }).last()).toBeVisible();
  await expect(screen.getByText(question, { exact: true }).last()).toBeVisible();
  await expect(screen.getByText('健康と活動', { exact: true })).toHaveCount(0);

  // 文書に残す stays in the top-right menu and opens the saved review.
  await tapControl(screen.getByLabel('その他').last());
  await tapControl(screen.getByRole('button', { name: '文書に残す', exact: true }));
  await expect(screen.getByRole('button', { name: '閉じる', exact: true }).last()).toBeVisible({ timeout: 10_000 });
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());

  // Health is shown only after it is chosen in ジャーナルに残すもの.
  await tapControl(screen.getByLabel('その他').last());
  await tapControl(screen.getByRole('button', { name: 'ジャーナルに残すもの', exact: true }));
  const healthSwitch = screen.getByRole('switch', { name: /健康/ }).first();
  await scrollToControl(screen, healthSwitch, { minimumY: 130, maximumY: 760 });
  await expect(healthSwitch).not.toBeChecked();
  await tapControl(healthSwitch);
  await expect(healthSwitch).toBeChecked();
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).last());
  await dismissHealthAccessIfNeeded(screen);
  // A system sheet leaves the accessibility bridge stale and its confirmation
  // alert behind; a fresh launch keeps the saved health choice and reopens recap.
  await relaunch(app, device, screen, []);
  await tapTab(screen, 'ジャーナル');
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'ふりかえりを開く', exact: true }));
  await expect(screen.getByText('自分に聞く', { exact: true })).toBeVisible({ timeout: 15_000 });
  const healthSection = screen.getByText('健康と活動', { exact: true });
  await scrollToControl(screen, healthSection, { minimumY: 130, maximumY: 760 });
  await expect(healthSection).toBeVisible();
});

test('task drafts wait for permission, create one after yes, open with the reason and stay discarded', { timeout: 360_000 }, async ({ app, device, screen }) => {
  const title = `宿題の会議 ${randomUUID().slice(0, 6)}`;
  const taskTitle = '部長に見せる提案スライドを作る';
  const { identity, database, meetingID } = await seedMeeting(app, device, screen, {
    title, summary: '## 会議の概要\n新商品の試用について話しました。', tasks: [{ title: taskTitle }],
  });
  await openMeetingFromHome(app, device, screen, title, ['-MEMORA_TASK_DRAFT_FIXTURE', 'outline'], identity.bundleId);
  await openDraftSection(screen, taskTitle);
  const offer = screen.getByText('下書きを、先に作っておきますか？', { exact: true }).last();
  await expect(offer).toBeVisible({ timeout: 15_000 });
  // Nothing is made before the person says yes.
  expect(storedDocuments(database).filter(doc => doc.draftOrigin?.taskID?.toLowerCase() === storedTasks(database).find(t => t.title === taskTitle)?.id?.toLowerCase())).toHaveLength(0);
  await expect(screen.getByText('下書きを作っています', { exact: true })).toHaveCount(0);

  await tapControl(screen.getByTestId('meeting.task.draft.accept'));
  const card = screen.getByTestId('meeting.task.draft').last();
  await expect(card).toBeVisible({ timeout: 20_000 });
  await expect(screen.getByText('スライドの下書き', { exact: true }).last()).toBeVisible();
  const drafts = () => storedDocuments(database).filter(doc => doc.draftOrigin?.meetingID?.toLowerCase() === meetingID.toLowerCase());
  await expect.poll(() => drafts().length).toBe(1);
  expect(drafts()[0].draftOrigin.taskTitle).toBe(taskTitle);
  expect(drafts()[0].draftOrigin.taskID.toLowerCase()).toBe(storedTasks(database).find(t => t.title === taskTitle)!.id.toLowerCase());

  await tapControl(card);
  await expect(screen.getByTestId('document.draftReason')).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByTestId('document.draftReason')).toHaveText(new RegExp(escaped(taskTitle)));
  await expect(screen.getByText(/（要確認）の所は、直してから使ってください/)).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await expect(card).toBeVisible();

  // Discarding it removes the card and never makes another for the same step.
  const discardable = screen.getByTestId('meeting.task.draft').last();
  await scrollToControl(screen, discardable, { minimumY: 130, maximumY: 720 });
  await discardable.longPress({ duration: 900 });
  await expect(screen.getByRole('button', { name: 'いらない', exact: true })).toBeVisible({ timeout: 5_000 });
  await tapControl(screen.getByRole('button', { name: 'いらない', exact: true }));
  await expect.poll(() => drafts().length).toBe(0);
  await expect(screen.getByTestId('meeting.task.draft')).toHaveCount(0);
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByRole('button', { name: new RegExp('^' + escaped(title)) }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + escaped(title)) }).first());
  await openDraftSection(screen, taskTitle);
  await settle(600);
  expect(drafts()).toHaveLength(0);
  await expect(screen.getByTestId('meeting.task.draft')).toHaveCount(0);
});

test('task drafts never start after refusal, stay absent when no engine is usable, and old or ineligible steps are skipped', { timeout: 420_000 }, async ({ app, device, screen }) => {
  // Refuse the first prompt: no draft is made and the offer is gone.
  const refusedTitle = `断る会議 ${randomUUID().slice(0, 6)}`;
  const refusedTask = '部長に見せる提案スライドを作る';
  let seeded = await seedMeeting(app, device, screen, { title: refusedTitle, tasks: [{ title: refusedTask }] });
  await openMeetingFromHome(app, device, screen, refusedTitle, ['-MEMORA_TASK_DRAFT_FIXTURE', 'outline'], seeded.identity.bundleId);
  await openDraftSection(screen, refusedTask);
  await expect(screen.getByText('下書きを、先に作っておきますか？', { exact: true }).last()).toBeVisible({ timeout: 15_000 });
  await tapControl(screen.getByTestId('meeting.task.draft.refuse'));
  await expect(screen.getByText('下書きを、先に作っておきますか？', { exact: true })).toHaveCount(0);
  await settle(500);
  expect(storedDocuments(seeded.database)).toHaveLength(0);
  await tapControl(screen.getByTestId('BackButton').first());
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + escaped(refusedTitle)) }).first());
  await openDraftSection(screen, refusedTask);
  await settle(500);
  expect(storedDocuments(seeded.database)).toHaveLength(0);
  await expect(screen.getByText('下書きを、先に作っておきますか？', { exact: true })).toHaveCount(0);

  // A task that needs no document gets no offer.
  const noneTitle = `写真の会議 ${randomUUID().slice(0, 6)}`;
  seeded = await seedMeeting(app, device, screen, { title: noneTitle, tasks: [{ title: '棚の写真を撮る' }] });
  await openMeetingFromHome(app, device, screen, noneTitle, ['-MEMORA_TASK_DRAFT_FIXTURE', 'outline'], seeded.identity.bundleId);
  await openDraftSection(screen, '棚の写真を撮る');
  await settle(600);
  expect(storedDocuments(seeded.database)).toHaveLength(0);
  await expect(screen.getByText('下書きを、先に作っておきますか？', { exact: true })).toHaveCount(0);

  // Meetings older than three days are not filled in retroactively.
  const oldTitle = `古い会議 ${randomUUID().slice(0, 6)}`;
  seeded = await seedMeeting(app, device, screen, {
    title: oldTitle, createdAt: referenceNow(-4 * 24 * 60 * 60), tasks: [{ title: '部長に見せる提案スライドを作る' }],
  });
  await openMeetingFromHome(app, device, screen, oldTitle, ['-MEMORA_TASK_DRAFT_FIXTURE', 'outline'], seeded.identity.bundleId);
  await openDraftSection(screen, '部長に見せる提案スライドを作る');
  await settle(800);
  expect(storedDocuments(seeded.database)).toHaveLength(0);
  await expect(screen.getByText('下書きを、先に作っておきますか？', { exact: true })).toHaveCount(0);
});

test('meeting detail keeps the summary and transcript readable while regenerating or after failure, and exposes the transcript while the first summary waits', { timeout: 420_000 }, async ({ app, device, screen }) => {
  const baseSummary = '## 会議の概要\n前の要約をそのまま読めます。担当は田中さんです。';
  const baseTranscript = '前の文字起こしもそのまま読めます。';
  const regenTitle = `作り直し中の会議 ${randomUUID().slice(0, 6)}`;
  let seeded = await seedMeeting(app, device, screen, {
    title: regenTitle, summary: baseSummary, transcript: [{ speaker: '話者1', text: baseTranscript }],
    status: { organizing: { _0: '要約を作り直しています' } },
  });
  await openMeetingFromHome(app, device, screen, regenTitle, [], seeded.identity.bundleId);
  await expect(screen.getByText(/前の要約をそのまま読めます/).first()).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByText('うまくいきませんでした', { exact: true })).toHaveCount(0);
  await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }).first());
  await expect(screen.getByText(new RegExp(baseTranscript)).first()).toBeVisible({ timeout: 10_000 });

  const failedTitle = `止まった会議 ${randomUUID().slice(0, 6)}`;
  seeded = await seedMeeting(app, device, screen, {
    title: failedTitle, summary: baseSummary, transcript: [{ speaker: '話者1', text: baseTranscript }],
    status: { failed: { _0: '要約を作り直せませんでした' } },
  });
  await openMeetingFromHome(app, device, screen, failedTitle, [], seeded.identity.bundleId);
  await expect(screen.getByText(/前の要約をそのまま読めます/).first()).toBeVisible({ timeout: 15_000 });
  await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }).first());
  await expect(screen.getByText(new RegExp(baseTranscript)).first()).toBeVisible({ timeout: 10_000 });

  const waitingTitle = `最初の要約待ち ${randomUUID().slice(0, 6)}`;
  seeded = await seedMeeting(app, device, screen, {
    title: waitingTitle, summary: '', transcript: [{ speaker: '話者1', text: baseTranscript }],
    status: { organizing: { _0: '最初の要約をまとめています' } },
  });
  await openMeetingFromHome(app, device, screen, waitingTitle, [], seeded.identity.bundleId);
  const read = screen.getByTestId('record.readWhileWorking');
  await expect(read).toBeVisible({ timeout: 15_000 });
  await expect(read).toHaveAccessibleName('文字起こしを読む');
  await tapControl(read);
  await expect(screen.getByText(new RegExp(baseTranscript)).first()).toBeVisible({ timeout: 10_000 });

  const emptyFailedTitle = `読めるものがない失敗 ${randomUUID().slice(0, 6)}`;
  seeded = await seedMeeting(app, device, screen, {
    title: emptyFailedTitle, summary: '', transcript: [], status: { failed: { _0: '文字起こしも要約もありません' } },
  });
  await openMeetingFromHome(app, device, screen, emptyFailedTitle, [], seeded.identity.bundleId);
  await expect(screen.getByText('うまくいきませんでした', { exact: true }).first()).toBeVisible({ timeout: 15_000 });
});

test('backup restore: a package from before the new journal fields and a current package both restore', { timeout: 420_000 }, async ({ app, device, screen }) => {
  const ref = (date = new Date()) => date.getTime() / 1000 - 978307200;
  const now = new Date();
  const dayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const dayKey = String(Math.floor(dayStart.getTime() / 1000));
  const entryBase = {
    summary: '', source: 'iphone', kind: 'memo', origin: 'manual', personIDs: [],
  };

  async function openDataSettings() {
    await tapControl(screen.getByLabel('メニュー').first());
    await tapControl(screen.getByTestId('sidebar.settings'));
    await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
    const data = screen.getByTestId('settings.category.data').first();
    await scrollToControl(screen, data);
    await tapControl(data);
    await expect(screen.getByText('容量とバックアップ', { exact: true }).last()).toBeVisible();
  }
  async function leaveDataSettings() {
    const closeAlert = screen.getByRole('button', { name: '閉じる', exact: true }).last();
    if (await closeAlert.isVisible().catch(() => false)) await tapControl(closeAlert);
    await tapControl(screen.getByTestId('BackButton').first());
    await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
    await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());
    await expect(screen.getByTestId('settings.profile').first()).not.toBeVisible();
  }

  // Previous format: no kept words, no question stored with the answer.
  const oldEntryTitle = `前のバックアップのメモ ${Date.now()}`;
  await launchMemora(app, device, screen);
  let identity = await device.foregroundApp();
  let container = appDataContainer(identity.bundleId!);
  await device.closeApp();
  const oldFolder = join(container, 'Documents', 'old-kit');
  mkdirSync(oldFolder, { recursive: true });
  writeFileSync(join(oldFolder, 'manifest.json'), JSON.stringify({
    version: 1,
    exportedAt: ref(),
    meetings: [], spaces: [], tasks: [], people: [], aiHistory: [],
    lifeLogEntries: [{
      id: randomUUID().toUpperCase(), createdAt: ref(), title: oldEntryTitle, ...entryBase,
    }],
    audioFileNames: [], photoFileNames: [],
  }));
  await relaunch(app, device, screen, ['-MEMORA_RESTORE_FIXTURE', 'old-kit'], identity.bundleId!);
  await openDataSettings();
  await expect(screen.getByText('バックアップから復元しました。', { exact: true })).toBeVisible({ timeout: 20_000 });
  await leaveDataSettings();
  await tapTab(screen, 'ジャーナル');
  await expect(screen.getByText(oldEntryTitle, { exact: true }).last()).toBeVisible({ timeout: 15_000 });

  // Current format: reflection question and kept words travel in the backup.
  const newEntryTitle = `復元した問いの答え ${Date.now()}`;
  const meetingID = randomUUID();
  const restoredQuote = '残した言葉の確認';
  await launchMemora(app, device, screen);
  identity = await device.foregroundApp();
  container = appDataContainer(identity.bundleId!);
  await device.closeApp();
  const newFolder = join(container, 'Documents', 'new-kit');
  mkdirSync(newFolder, { recursive: true });
  writeFileSync(join(newFolder, 'manifest.json'), JSON.stringify({
    version: 2,
    exportedAt: ref(),
    meetings: [{
      id: meetingID, title: 'バックアップ確認の会議', createdAt: ref(new Date(now.getTime() - 3_600_000)),
      duration: 60, source: 'recording', status: { ready: {} }, summary: 'バックアップから戻した会議です。',
      keyPoints: [], decisions: [], openQuestions: [], transcript: [],
    }],
    spaces: [], tasks: [], people: [], aiHistory: [],
    lifeLogEntries: [{
      id: randomUUID().toUpperCase(), createdAt: ref(), title: newEntryTitle, ...entryBase,
      promptQuestion: 'よかったことは？',
    }],
    keptQuotes: { [dayKey]: { meetingID, text: restoredQuote } },
    audioFileNames: [], photoFileNames: [],
  }));
  await relaunch(app, device, screen, ['-MEMORA_RESTORE_FIXTURE', 'new-kit'], identity.bundleId!);
  await openDataSettings();
  await expect(screen.getByText('バックアップから復元しました。', { exact: true })).toBeVisible({ timeout: 20_000 });
  await leaveDataSettings();
  await tapTab(screen, 'ジャーナル');
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'ふりかえりを開く', exact: true }));
  await expect(screen.getByText('自分に聞く', { exact: true })).toBeVisible({ timeout: 15_000 });
  await scrollToControl(screen, screen.getByText(newEntryTitle, { exact: true }).last(), { minimumY: 130, maximumY: 760 });
  await expect(screen.getByText(newEntryTitle, { exact: true }).last()).toBeVisible();
  await expect(screen.getByText('よかったことは？', { exact: true }).last()).toBeVisible();
  await scrollToControl(screen, screen.getByText(restoredQuote, { exact: true }).last(), { minimumY: 130, maximumY: 760 });
  await expect(screen.getByText(restoredQuote, { exact: true }).last()).toBeVisible();
});

test('ask AI: an existing conversation opens at its last line without a large blank gap', { timeout: 240_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshDatabase(app, device, screen);
  await device.closeApp();
  const base = referenceNow(-600);
  const turns: any[] = [];
  for (let index = 0; index < 12; index++) {
    turns.push({
      id: randomUUID(), role: 'user', text: index === 0 ? '最初の質問です。' : `途中の質問 ${index}`,
      createdAt: base + index * 20, wasInterrupted: false, didChangeData: false, pluginIDs: [],
      sources: [], documentIDs: [], webResearchReportIDs: [],
    });
    turns.push({
      id: randomUUID(), role: 'assistant',
      text: index === 11
        ? '最後の回答です。ここまで読めます。'
        : `過去の長い回答 ${index} です。${'記録で確認できた内容を、順番に並べて説明します。'.repeat(3)}`,
      createdAt: base + index * 20 + 2, finishedAt: base + index * 20 + 3,
      wasInterrupted: false, didChangeData: false, pluginIDs: [],
      sources: [], documentIDs: [], webResearchReportIDs: [],
    });
  }
  const snapshot = { version: 1, conversationID: randomUUID(), turns };
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memora.activeAIConversation.v1.personal',X'${hexJson(snapshot)}',0);`);
  await relaunch(app, device, screen, [], identity.bundleId!);
  await tapTab(screen, 'Ask AI');
  const last = screen.getByText('最後の回答です。ここまで読めます。', { exact: true }).last();
  await expect(last).toBeVisible({ timeout: 15_000 });
  const lastBox = await last.boundingBox();
  const composerBox = await screen.getByTestId('ai.composer.input').boundingBox();
  expect((lastBox?.y ?? 9999) + (lastBox?.height ?? 0)).toBeLessThanOrEqual((composerBox?.y ?? 0) + 2);
  await expect(screen.getByTestId('conversation.jumpToLatest')).toHaveCount(0);
  await expect(screen.getByText(/最初の質問です。/)).toHaveCount(0);
});
