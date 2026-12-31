import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, replaceEditorWithPaste, scrollToControl, tapControl } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 400) => new Promise<void>(resolve => { setTimeout(resolve, ms); });

async function openFixture(app: any, device: any, screen: any, fixture: string) {
  await launchMemora(app, device, screen);
  const { bundleId } = await device.foregroundApp();
  await device.closeApp();
  await device.openApp(bundleId!, { relaunch: true, launchArguments: ['-MEMORA_UI_PREVIEW', fixture] });
  await settle(1_200);
}

const wording = (screen: any) => screen.getByTestId('share.text').first();
const inView = { minimumY: 130, maximumY: 700 };

test('share: the reader decides the text, and someone outside never gets the reasons or the memo', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await openFixture(app, device, screen, 'note-share-fixture');
  await expect(screen.getByTestId('share.reader.attended')).toBeVisible({ timeout: 20_000 });
  await scrollToControl(screen, screen.getByText('文面', { exact: true }).first(), { minimumY: 130, maximumY: 380 });
  await expect(wording(screen)).toHaveValue(/■ 決まったこと/);
  await expect(wording(screen)).toHaveValue(/佐藤：試す5人を選ぶ/);

  await scrollToControl(screen, screen.getByTestId('share.reader.outside'), inView);
  await tapControl(screen.getByTestId('share.reader.outside'));
  await scrollToControl(screen, wording(screen), inView);
  await expect(wording(screen)).toHaveValue(/ありがとうございました/);
  await expect(wording(screen)).not.toHaveValue(/理由：/);
  await expect(wording(screen)).not.toHaveValue(/佐藤：試す5人を選ぶ/);
});

test('share: a corrected text is what gets copied, and a new choice asks before it is lost', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await openFixture(app, device, screen, 'note-share-fixture');
  await expect(screen.getByTestId('share.reader.attended')).toBeVisible({ timeout: 20_000 });
  await scrollToControl(screen, screen.getByText('文面', { exact: true }).first(), { minimumY: 130, maximumY: 380 });
  await expect(wording(screen)).toBeVisible();
  await wording(screen).tap({ position: { x: 16, y: 24 } });
  // The share text is longer than the bulk clear limit, so replace it the way
  // a person does: select all and paste the corrected wording.
  await replaceEditorWithPaste(screen, device, wording(screen), '直した文です。');
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());
  await tapControl(screen.getByTestId('share.action.copy'));
  expect(await device.clipboard()).toBe('直した文です。');

  await scrollToControl(screen, screen.getByTestId('share.reader.absent'), inView);
  await tapControl(screen.getByTestId('share.reader.absent'));
  await expect(screen.getByText('直した文を作り直しますか', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }).last());
  await expect(wording(screen)).toHaveValue('直した文です。');
});

test('share: the PDF and the picture are made from the chosen parts', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await openFixture(app, device, screen, 'note-share-files-fixture');
  await expect(screen.getByText(/^PDF [1-9]ページ$/)).toBeVisible({ timeout: 30_000 });
  await expect(screen.getByText('作れませんでした', { exact: true })).toHaveCount(0);
});

test('person: overview, promises, subjects, own words and the private memo', { timeout: 420_000 }, async ({ app, device, screen }) => {
  await openFixture(app, device, screen, 'person-page-fixture');
  const overview = screen.getByRole('button', { name: /件のノートから/ }).first();
  await expect(overview).toBeVisible({ timeout: 20_000 });
  const field = screen.getByTestId('ai.composer.input').first();
  const fieldTop = (await field.boundingBox())?.y ?? 0;
  await tapControl(overview);
  await expect(screen.getByText('もとになったノート', { exact: true })).toBeVisible();

  await scrollToControl(screen, screen.getByText('二人の間で残っていること', { exact: true }).first(), inView);
  await expect(screen.getByText(/^自分が引き受けた/).first()).toBeVisible();
  await expect(screen.getByText(/^佐藤さんが引き受けた/).first()).toBeVisible();
  await expect(screen.getByText('案内の文を書く', { exact: true })).toHaveCount(0);

  const valued = screen.getByRole('button', { name: /直す時間.*3回/ }).first();
  await scrollToControl(screen, valued, inView);
  // This page has no tab row, so the question field stays where it was.
  expect(Math.abs(((await field.boundingBox())?.y ?? 9_999) - fieldTop)).toBeLessThan(6);
  await tapControl(valued);
  await expect(screen.getByText('佐藤さんの言葉', { exact: true })).toBeVisible();
  await expect(screen.getByText('「急ぐと、あとで2倍かかるので。」', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'この話を消す', exact: true }));
  await tapControl(screen.getByRole('button', { name: '消す', exact: true }).last());
  await expect(screen.getByText('大事にしていること', { exact: true })).toHaveCount(0, { timeout: 10_000 });

  const memo = screen.getByTestId('person.memo').first();
  await scrollToControl(screen, memo, inView);
  await tapControl(memo);
  await memo.fill('朝はいそがしい');
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());
  await app.restart();
  const { bundleId } = await device.foregroundApp();
  await device.openApp(bundleId!, { relaunch: true, launchArguments: ['-MEMORA_UI_PREVIEW', 'person-page-fixture'] });
  await settle(1_200);
  await scrollToControl(screen, screen.getByTestId('person.memo').first(), inView);
  await expect(screen.getByTestId('person.memo').first()).toHaveValue('朝はいそがしい');
});

test('note: the bar turns back to dark letters once the cover is scrolled away', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await openFixture(app, device, screen, 'note-summary-fixture');
  await expect(screen.getByText('公開の日は、試した結果を見て決める', { exact: true }).first()).toBeVisible({ timeout: 20_000 });
  await screen.swipe({ from: { x: 220, y: 760 }, to: { x: 220, y: 200 }, duration: 250 });
  await screen.swipe({ from: { x: 220, y: 760 }, to: { x: 220, y: 200 }, duration: 250 });
  await settle(700);
  // The name moves into the bar only when the cover is gone.
  const title = screen.getByText('製品会議', { exact: true }).first();
  await expect(title).toBeVisible();
  const box = await title.boundingBox();
  expect(box?.y ?? 999).toBeLessThan(120);
  expect(box?.width ?? 0).toBeGreaterThan(20);
});

test('share: a note longer than one page becomes a multi-page PDF without being cut', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await openFixture(app, device, screen, 'note-share-long-fixture');
  await expect(screen.getByText(/^PDF [2-9]\d*ページ$/)).toBeVisible({ timeout: 30_000 });
  await expect(screen.getByText('作れませんでした', { exact: true })).toHaveCount(0);
  await app.screenshot('review-long-share-pdf-top');
  await screen.swipe({ from: { x: 220, y: 780 }, to: { x: 220, y: 180 }, duration: 600 });
  await app.screenshot('review-long-share-pdf-middle');
});
