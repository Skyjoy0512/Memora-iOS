import { randomUUID } from 'node:crypto';
import { join } from 'node:path';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { appDataContainer, sql, writeMeetings } from './sqlite-fixture-helpers';
import { launchMemora, replaceEditorWithPaste, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 400) => new Promise<void>(resolve => { setTimeout(resolve, ms); });
const referenceNow = (offsetSeconds = 0) => Date.now() / 1000 - 978_307_200 + offsetSeconds;
const hexJson = (value: unknown) => Buffer.from(JSON.stringify(value)).toString('hex');

function baseMeeting(id: string, title: string, overrides: Record<string, unknown> = {}) {
  return {
    id, title, createdAt: referenceNow(-3_600), duration: 2_880, source: 'recording',
    status: { ready: {} }, summary: '## 会議の概要\n前の版の要約です。',
    keyPoints: [], decisions: [], openQuestions: [], transcript: [],
    ...overrides,
  };
}

async function freshApp(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  const container = appDataContainer(identity.bundleId!);
  const database = join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  await device.closeApp();
  return { identity, container, database };
}

async function launchPreview(app: any, device: any, screen: any, fixture: string) {
  const fresh = await freshApp(app, device, screen);
  await device.openApp(fresh.identity.bundleId!, {
    relaunch: true,
    launchArguments: ['-MEMORA_UI_PREVIEW', fixture],
  });
  await settle(900);
  return fresh;
}

async function openSummaryFixture(app: any, device: any, screen: any) {
  const fresh = await launchPreview(app, device, screen, 'note-summary-fixture');
  await expect(screen.getByText('公開の日は、試した結果を見て決める', { exact: true }).first())
    .toBeVisible({ timeout: 20_000 });
  return fresh;
}

test('note summary: cover sentence, count chip and 22:18 face lead to the right content', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await openSummaryFixture(app, device, screen);
  const chip = screen.getByRole('button', { name: /^決まった、3件$/ }).first();
  await scrollToControl(screen, chip, { minimumY: 130, maximumY: 760 });
  await tapControl(chip);
  const heading = screen.getByText('決まったこと', { exact: true }).first();
  await expect(heading).toBeVisible();
  await expect(screen.getByText('公開の日は、試した結果を見て決める', { exact: true }).last()).toBeVisible();
  const box = await heading.boundingBox();
  expect(box?.y ?? 0).toBeGreaterThan(110);

  const face = screen.getByRole('button', { name: /^佐藤の発言、22:18$/ }).first();
  await scrollToControl(screen, face, { minimumY: 130, maximumY: 760 });
  await tapControl(face);
  await expect(screen.getByText('22:18', { exact: true }).first()).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByRole('button', { name: /^試す人は10人の予定でしたが、1月に時間を取れる5人に減らしましょう。$/ }).first())
    .toBeVisible({ timeout: 10_000 });
});

test('note summary: editing the whole sentence keeps the edited text and the talk after reopening', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await openSummaryFixture(app, device, screen);
  const original = '1月22日の公開は、直す時間が3日しかないため取りやめた。先に5人に使ってもらい、直す量を見てから日を決める。予算は案が2つそろってから、次の会議で話す。';
  const edited = '公開は、試した結果を見てから決める。予算は次の会議で話す。';
  const lead = screen.getByRole('button', { name: original, exact: true }).first();
  await scrollToControl(screen, lead, { minimumY: 130, maximumY: 760 });
  await tapControl(lead);
  const editor = screen.getByRole('textbox', { name: '本文', exact: true });
  await expect(editor).toHaveValue(original);
  await replaceEditorWithPaste(screen, device, editor, edited);
  await expect(editor).toHaveValue(edited);
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }));
  await expect(screen.getByRole('textbox', { name: '本文', exact: true })).toHaveCount(0, { timeout: 10_000 });

  await tapControl(screen.getByTestId('BackButton').first());
  await tapTab(screen, 'ホーム');
  const row = screen.getByRole('button', { name: /^製品会議/ }).first();
  await expect(row).toBeVisible({ timeout: 20_000 });
  await tapControl(row);
  await expect(screen.getByText(edited, { exact: false }).first()).toBeVisible({ timeout: 15_000 });
  const talk = screen.getByText('話したこと', { exact: true }).first();
  await scrollToControl(screen, talk, { minimumY: 130, maximumY: 760 });
  await expect(talk).toBeVisible();
  await expect(screen.getByRole('button', { name: /使ってもらってから、日を決めたい/ }).first()).toBeVisible();
});

test('note summary: long-pressing a picture removes it and Undo puts it back', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await openSummaryFixture(app, device, screen);
  const picture = screen.getByLabel(/^試すのは10人から5人に減らす/).first();
  await scrollToControl(screen, picture, { minimumY: 130, maximumY: 760 });
  // Let scroll momentum finish before holding the picture.
  await settle(1_500);
  await picture.longPress({ duration: 1_200 });
  const remove = screen.getByRole('button', { name: 'この絵を外す', exact: true }).first();
  await expect(remove).toBeVisible({ timeout: 5_000 });
  await tapControl(remove);
  const undo = screen.getByRole('button', { name: '元に戻す', exact: true });
  await expect(undo).toBeVisible({ timeout: 5_000 });
  await expect(screen.getByLabel(/^試すのは10人から5人に減らす/)).toHaveCount(0);
  await tapControl(undo);
  await expect(screen.getByLabel(/^試すのは10人から5人に減らす/).first()).toBeVisible({ timeout: 10_000 });
});

test('note summary: the thread shows the current and previous public date and opens the earlier note', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchPreview(app, device, screen, 'note-thread-fixture');
  await expect(screen.getByText('公開の日は、試した結果を見て決める', { exact: true }).first()).toBeVisible({ timeout: 20_000 });
  await expect(screen.getByText('公開の日 · 11/20(金)', { exact: true }).first()).toBeVisible();
  await expect(screen.getByText('11/13(金)', { exact: true }).first()).toBeVisible();
  const previous = screen.getByRole('button', { name: /公開は1月22日に延ばす/ }).first();
  await scrollToControl(screen, previous, { minimumY: 130, maximumY: 760 });
  await tapControl(previous);
  await expect(screen.getByText('公開は1月22日に延ばす', { exact: true }).first()).toBeVisible({ timeout: 15_000 });
});

test('note summary: a legacy record without a presentation still shows its full summary', { timeout: 240_000 }, async ({ app, device, screen }) => {
  const { identity, database } = await freshApp(app, device, screen);
  const title = `前の見た目 ${randomUUID().slice(0, 5)}`;
  writeMeetings(database, [baseMeeting(randomUUID(), title, {
    summary: '## 会議の概要\n前の版の要約です。\n\n## 決まったこと\n- 前の内容を残します。',
    decisions: ['前の内容を残します。'],
  })]);
  await device.openApp(identity.bundleId!, { relaunch: true });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');
  const row = screen.getByRole('button', { name: new RegExp('^' + title) }).first();
  await expect(row).toBeVisible({ timeout: 20_000 });
  await tapControl(row);
  await expect(screen.getByText(/前の版の要約です/).first()).toBeVisible({ timeout: 15_000 });
  await expect(screen.getByText(/前の内容を残します/).first()).toBeVisible();
  await expect(screen.getByText('決まったこと', { exact: true }).first()).toBeVisible();
});
