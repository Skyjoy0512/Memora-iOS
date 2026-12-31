import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, scrollToControl, tapControl } from './ui-helpers';
import { captureTitled } from './visual-capture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 500) => new Promise<void>(resolve => { setTimeout(resolve, ms); });

async function openFixture(app: any, device: any, screen: any, fixture: string) {
  await launchMemora(app, device, screen);
  const { bundleId } = await device.foregroundApp();
  await device.closeApp();
  await device.openApp(bundleId!, { relaunch: true, launchArguments: ['-MEMORA_UI_PREVIEW', fixture] });
  await settle(1_600);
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

const page = async (screen: any) => {
  await screen.swipe({ from: { x: 220, y: 780 }, to: { x: 220, y: 200 }, duration: 700 });
  await settle(600);
};

test('share captures: the sheet, someone outside, the text and the files', { timeout: 600_000 }, async ({ app, device, screen }) => {
  await openFixture(app, device, screen, 'note-share-fixture');
  await expect(screen.getByTestId('share.reader.attended')).toBeVisible({ timeout: 20_000 });
  await captureBoth(app, device, screen, 'qa-share-sheet');
  await tapControl(screen.getByTestId('share.reader.outside'));
  await captureBoth(app, device, screen, 'qa-share-outside');
  await scrollToControl(screen, screen.getByText('文面', { exact: true }).first(), { minimumY: 130, maximumY: 380 });
  await captureBoth(app, device, screen, 'qa-share-text');

  await openFixture(app, device, screen, 'note-share-files-fixture');
  await expect(screen.getByText(/^PDF [1-9]ページ$/)).toBeVisible({ timeout: 30_000 });
  await captureBoth(app, device, screen, 'qa-share-files-pdf');
  await scrollToControl(screen, screen.getByText('画像', { exact: true }).first(), { minimumY: 130, maximumY: 700 });
  await captureBoth(app, device, screen, 'qa-share-files-image');
});

test('person captures: top, middle, bottom and one subject', { timeout: 600_000 }, async ({ app, device, screen }) => {
  await openFixture(app, device, screen, 'person-page-fixture');
  await expect(screen.getByRole('button', { name: /件のノートから/ }).first()).toBeVisible({ timeout: 20_000 });
  await captureBoth(app, device, screen, 'qa-person-page-top');
  await scrollToControl(screen, screen.getByText('よく話すこと', { exact: true }).first(), { minimumY: 130, maximumY: 700 });
  await captureBoth(app, device, screen, 'qa-person-page-middle');
  await scrollToControl(screen, screen.getByText('一緒に出たノート', { exact: true }).first(), { minimumY: 130, maximumY: 700 });
  await captureBoth(app, device, screen, 'qa-person-page-bottom');
  const valued = screen.getByRole('button', { name: /直す時間.*3回/ }).first();
  await scrollToControl(screen, valued, { minimumY: 130, maximumY: 700 });
  await tapControl(valued);
  await settle(600);
  await captureBoth(app, device, screen, 'qa-person-topic');
});

test('picture captures: every drawing further down the four pages', { timeout: 900_000 }, async ({ app, device, screen }) => {
  const titles: Record<string, string> = {
    changes: '公開の日は、試した結果を見て決める', numbers: '来客が、3週続けて増えた',
    people: '決めるのは高橋部長', lists: '駅に近いのはB、安いのはA',
  };
  for (const [group, title] of Object.entries(titles)) {
    await openFixture(app, device, screen, `summary-views-${group}`);
    await expect(screen.getByText(title, { exact: true }).first()).toBeVisible({ timeout: 20_000 });
    for (let part = 2; part <= 4; part++) {
      await page(screen);
      // These are for reading by eye, not baselines: each page has another title.
      await app.screenshot(`review-summary-views-${group}-${part}`);
    }
  }
});
