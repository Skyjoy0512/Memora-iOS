import { randomUUID } from 'node:crypto';
import { join } from 'node:path';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { appDataContainer, sql, writeMeetings } from './sqlite-fixture-helpers';
import { focusComposer, launchMemora, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';
import { captureTitled } from './visual-capture-helpers';

const settle = (ms = 450) => new Promise<void>(resolve => { setTimeout(resolve, ms); });

async function captureBoth(app: any, device: any, screen: any, name: string) {
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(650);
    expect(await captureTitled(app, screen, `${name}-${appearance}`)).toBe(true);
  }
  await device.setAppearance('light');
  await settle(400);
}

async function relaunch(app: any, device: any, screen: any, launchArguments: string[], bundleId?: string) {
  const id = bundleId ?? (await device.foregroundApp()).bundleId!;
  await device.closeApp();
  await device.openApp(id, { relaunch: true, launchArguments });
  await requireRootMenu(app, screen);
}

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('visual regression: motion settings notifications', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  const notifications = screen.getByTestId('settings.category.notifications').first();
  await expect(notifications).toBeVisible();
  await tapControl(notifications);
  await expect(screen.getByText('タスクの期限', { exact: true })).toBeVisible();
  await settle(600);
  await captureBoth(app, device, screen, 'qa-settings-notifications');
});

test('visual regression: Ask AI jump arrow during a growing answer', { timeout: 360_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await relaunch(app, device, screen, ['-MEMORA_AI_STREAM_FIXTURE', 'slow']);
  await tapTab(screen, 'Ask AI');
  const input = await focusComposer(screen);
  const question = '来週の打ち合わせに向けて、決まったことを整理して。';
  await input.fill(question);
  await expect(input).toHaveValue(question);
  await tapControl(screen.getByTestId('ai.composer.send'));
  const arrow = screen.getByTestId('conversation.jumpToLatest');
  await expect(arrow).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByRole('button', { name: '回答を停止', exact: true })).toBeVisible();
  // Pin the reading position to the top while the answer pauses mid-stream, so
  // the capture does not depend on how far the one-time question scroll ran.
  for (let swipe = 0; swipe < 5; swipe++) {
    await screen.swipe({ from: { x: 390, y: 250 }, to: { x: 390, y: 540 }, duration: 320 });
    await settle(120);
  }
  await expect(arrow).toBeVisible();
  await settle(400);
  await captureBoth(app, device, screen, 'qa-ask-jump');
});

test('visual regression: task draft offer, finished card and opened draft', { timeout: 600_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  const container = appDataContainer(identity.bundleId!);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  await device.closeApp();

  const title = '宿題の会議';
  const taskTitle = '部長に見せる提案スライドを作る';
  const meetingID = randomUUID();
  const fixedMeetingTime = 1_798_614_480 - 978_307_200;
  writeMeetings(database, [{
    id: meetingID, title, createdAt: fixedMeetingTime, duration: 120, source: 'recording',
    status: { ready: {} }, summary: '## 会議の概要\n新商品の試用について話しました。',
    keyPoints: [], decisions: [], openQuestions: [],
    transcript: [{ id: randomUUID(), speaker: '話者1', speakerIsCertain: true, timestamp: 0, text: '検証用の文字起こしです。' }],
  }]);
  const tasks = [{ id: randomUUID(), title: taskTitle, detail: '', meetingID, isCompleted: false, ownedByMe: true }];
  const taskHex = Buffer.from(JSON.stringify(tasks)).toString('hex');
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraTasks',X'${taskHex}',0);`);

  await device.openApp(identity.bundleId!, { relaunch: true, launchArguments: ['-MEMORA_TASK_DRAFT_FIXTURE', 'outline'] });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');
  const row = screen.getByRole('button', { name: /^宿題の会議/ }).first();
  await expect(row).toBeVisible({ timeout: 15_000 });
  await tapControl(row);
  await expect(screen.getByTestId('BackButton').first()).toBeVisible({ timeout: 10_000 });
  const task = screen.getByText(taskTitle, { exact: true }).last();
  await scrollToControl(screen, task, { minimumY: 130, maximumY: 720 });
  const offer = screen.getByText('下書きを、先に作っておきますか？', { exact: true }).last();
  await expect(offer).toBeVisible({ timeout: 15_000 });
  await settle(600);
  await captureBoth(app, device, screen, 'qa-task-draft-offer');

  await tapControl(screen.getByTestId('meeting.task.draft.accept'));
  const card = screen.getByTestId('meeting.task.draft').last();
  await expect(card).toBeVisible({ timeout: 20_000 });
  await expect(screen.getByText('スライドの下書き', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-task-draft-card');

  await tapControl(card);
  await expect(screen.getByTestId('document.draftReason')).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByTestId('document.draftReason')).toHaveText(new RegExp(taskTitle));
  await settle(700);
  await captureBoth(app, device, screen, 'qa-task-draft-detail');
});
