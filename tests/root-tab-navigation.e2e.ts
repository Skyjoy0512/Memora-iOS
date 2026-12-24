import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { randomUUID } from 'node:crypto';
import { seedSummaryFixture } from './summary-fixture-helpers';
import { sql } from './sqlite-fixture-helpers';
import { focusComposer, launchMemora, requireRootMenu, tapControl, tapTab } from './ui-helpers';

const destinations = [
  { name: 'ホーム', id: 'home' },
  { name: 'ライブラリ', id: 'files' },
  { name: 'Ask AI', id: 'askAI' },
];
const rootTabs = /^root\.tab\./;

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('bottom tabs keep three equally spaced destinations below the composer', { timeout: 120_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const tabs = destinations.map(({ id }) => screen.getByTestId(`root.tab.${id}`));
  const input = screen.getByTestId('ai.composer.input');
  const capture = screen.getByRole('button', { name: '追加メニュー', exact: true });
  await expect(tabs[0]).toBeSelected();

  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    for (const [index, { name }] of destinations.entries()) {
      await tapTab(screen, name);
      await expect(screen.getByTestId(rootTabs)).toHaveCount(3);
      await expect(tabs[index]).toBeSelected();
      await expect(input).toBeVisible();
      if (index === 2) await expect(capture).not.toBeVisible();
      else await expect(capture).toBeVisible();
      const frames = await Promise.all(tabs.map(tab => tab.boundingBox()));
      const field = await input.boundingBox();
      const [first, second, third] = frames;
      if (!field || !first || !second || !third) throw new Error('Missing tab or composer frame');
      const centers = [first, second, third].map(frame => frame.x + frame.width / 2);
      const pitch = centers[1] - centers[0];
      expect(centers[2] - centers[1]).toBeCloseTo(pitch, 0);
      expect(pitch).toBeLessThanOrEqual(82);
      for (const frame of [first, second, third]) {
        expect(frame.width).toBeGreaterThanOrEqual(44);
        expect(frame.height).toBeGreaterThanOrEqual(44);
      }
      if (index === 2) expect(Math.abs(centers[1] - (field.x + field.width / 2))).toBeLessThan(5);
      expect(field.y + field.height).toBeLessThan(first.y);
      await app.screenshot(`root-${index}-${appearance}`);
    }
  }
});

test('bottom tabs keep a folder workspace and its AI scope separate from Home', { timeout: 120_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  const title = 'ナビゲーション検証';
  await screen.getByPlaceholder('例：開発定例会').fill(title);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByText(title, { exact: true }).first()).toBeVisible();
  const input = screen.getByTestId('ai.composer.input');
  await expect(input).toHaveValue('このフォルダに質問');
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  await expect(screen.getByRole('button', { name: 'ファイル', exact: true, selected: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await app.screenshot('folder-chat');

  await tapTab(screen, 'ホーム');
  await expect(screen.getByText(title, { exact: true })).toHaveCount(0);
  await tapTab(screen, 'Ask AI');
  await expect(input).toHaveValue('Memoraに話しかける');
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByText(title, { exact: true }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
  await expect(input).toHaveValue('このフォルダに質問');
});

test('bottom tabs yield to the keyboard and restore the Ask AI draft on return', { timeout: 120_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'Ask AI');
  const input = await focusComposer(screen);
  await expect(screen.getByRole('keyboard')).toBeVisible();
  await expect(screen.getByTestId(rootTabs)).toHaveCount(0);
  const draft = '画面を移動しても保持する下書き';
  await input.fill(draft);
  await expect(input).toHaveValue(draft);
  await app.screenshot('ask-ai-with-keyboard');

  await tapControl(screen.getByTestId('ai.composer.model'));
  await expect(screen.getByText('モデルを選択', { exact: true }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: /^Auto/, selected: true })).toBeVisible();
  await app.screenshot('ask-ai-model-sheet');
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
  await expect(input).toBeFocused();
  await expect(input).toHaveValue(draft);
  await expect(screen.getByTestId(rootTabs)).toHaveCount(0);

  await screen.tapAt({ x: 215, y: 130 });
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tapTab(screen, 'ライブラリ');
  await tapTab(screen, 'Ask AI');
  await expect(input).toHaveValue(draft);
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'Ask AI');
  await expect(input).toHaveValue(draft);
});

test('bottom tabs temporarily give Library search the full screen', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }));
  const query = screen.getByTestId('collection.search.input');
  await expect(query).toBeFocused();
  await expect(screen.getByTestId(rootTabs)).toHaveCount(0);
  await expect(screen.getByTestId('ai.composer.input')).not.toBeVisible();
  await query.fill('一致しない記録');
  await expect(screen.getByText('見つかりませんでした', { exact: true }).first()).toBeVisible();
  await app.screenshot('library-search');
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
});

test('bottom tabs and the keyboard preserve the reading position in a long answer', { timeout: 180_000 }, async ({ app, device, screen }) => {
  const { database } = await seedSummaryFixture(app, device, screen);
  const createdAt = Date.now() / 1000 - 978307200;
  const turn = (role: 'user' | 'assistant', text: string) => ({
    id: randomUUID(), role, text, createdAt, wasInterrupted: false, didChangeData: false,
    pluginIDs: [], sources: [], documentIDs: [], webResearchReportIDs: [], suggestions: [],
  });
  const end = 'ここまでが検証用の回答です。';
  const sections = Array.from({ length: 24 }, (_, index) =>
    `## 確認事項 ${index + 1}\n\n担当と期日を記録で確認します。変更を反映する前に出典を読み返します。`);
  const snapshot = { version: 1, turns: [
    turn('user', '確認事項を読みたいです。'),
    turn('assistant', [...sections, end].join('\n\n')),
  ] };
  await device.closeApp();
  const data = Buffer.from(JSON.stringify(snapshot)).toString('hex');
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memora.activeAIConversation.v1.personal',X'${data}',0);`);
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'Ask AI');
  const latest = screen.getByText(end, { exact: true }).first();
  await expect(latest).toBeVisible();
  const input = screen.getByTestId('ai.composer.input');
  const tail = await latest.boundingBox();
  const composer = await input.boundingBox();
  if (!tail || !composer) throw new Error('Missing reply or composer frame');
  expect(tail.y + tail.height).toBeLessThan(composer.y);
  await screen.swipe({ from: { x: 215, y: 300 }, to: { x: 215, y: 680 }, duration: 480 });
  await expect(latest).not.toBeVisible();
  await focusComposer(screen);
  await expect(latest).not.toBeVisible();
  await screen.tapAt({ x: 215, y: 130 });
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await expect(latest).not.toBeVisible();
  await tapTab(screen, 'ライブラリ');
  await tapTab(screen, 'Ask AI');
  await expect(latest).not.toBeVisible();
  await app.screenshot('ask-ai-reading-position');

  // Downward scrolling collapses only the tab row; the composer stays with the
  // capture button row, and upward scrolling restores the three tabs.
  // Downward scrolling collapses the tab row by offset/opacity while keeping it
  // mounted; the tabs move below the composer and are no longer interactive until
  // scrolling up restores them.
  const homeTab = screen.getByTestId('root.tab.home');
  const expandedFrame = await homeTab.boundingBox();
  await screen.swipe({ from: { x: 180, y: 560 }, to: { x: 180, y: 240 }, duration: 520 });
  await expect(screen.getByTestId(rootTabs)).toHaveCount(3);
  await expect(screen.getByTestId('root.tab.askAI')).toBeSelected();
  await expect.poll(async () => (await homeTab.boundingBox())?.y ?? 0).toBeGreaterThan((expandedFrame?.y ?? 0) + 30);
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
  await screen.swipe({ from: { x: 180, y: 280 }, to: { x: 180, y: 560 }, duration: 520 });
  await expect(screen.getByTestId(rootTabs)).toHaveCount(3);
  await expect.poll(async () => Math.abs(((await homeTab.boundingBox())?.y ?? 999) - (expandedFrame?.y ?? 0))).toBeLessThan(4);
});

test('dragging the tab lens commits one destination on release', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const library = screen.getByTestId('root.tab.files');
  const home = screen.getByTestId('root.tab.home');
  const askAI = screen.getByTestId('root.tab.askAI');
  const start = await library.boundingBox();
  const finish = await askAI.boundingBox();
  if (!start || !finish) throw new Error('The tab bar has no hit targets');
  const leading = { x: start.x + start.width / 2, y: start.y + start.height / 2 };
  const trailing = { x: finish.x + finish.width / 2, y: finish.y + finish.height / 2 };

  await screen.swipe({ from: leading, to: trailing, duration: 460 });
  await expect(askAI).toBeSelected();
  await expect(home).not.toBeSelected();
  await expect(screen.getByTestId('ai.composer.input')).toHaveValue('Memoraに話しかける');
  await screen.swipe({ from: trailing, to: leading, duration: 180 });
  await expect(library).toBeSelected();
});

test('long pressing a tab selects it without opening a shortcut menu', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const library = screen.getByTestId('root.tab.files');
  const askAI = screen.getByTestId('root.tab.askAI');

  await askAI.longPress({ duration: 750 });
  await expect(askAI).toBeSelected();
  await expect(library).not.toBeSelected();
  await expect(screen.getByTestId('ai.composer.input')).toHaveValue('Memoraに話しかける');
  await expect(screen.getByText('質問履歴', { exact: true })).toHaveCount(0);
});

test('a short hold selects the tab', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const home = screen.getByTestId('root.tab.home');
  await home.longPress({ duration: 300 });
  await expect(home).toBeSelected();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
});

test('rapid taps settle on the last tab', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const tab of ['home', 'files', 'home', 'files'] as const) {
    await tapControl(screen.getByTestId('root.tab.' + tab));
  }
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
});

test('system links still select Library, the journal archive and Ask AI', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await device.openLink('memora://projects');
  let open = screen.getByRole('button', { name: '開く', exact: true });
  if (await open.isVisible()) await tapControl(open);
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  // The journal is no longer a tab; an old link opens its stored entries in
  // the Library instead of failing or creating an empty destination.
  await device.openLink('memora://journal');
  open = screen.getByRole('button', { name: '開く', exact: true });
  if (await open.isVisible()) await tapControl(open);
  // The archive is a reading route: it owns the screen and hides the tab bar.
  await expect(screen.getByText('ジャーナル（保管）', { exact: true }).first()).toBeVisible();
  await expect(screen.getByTestId(rootTabs)).toHaveCount(0);
  await device.openLink('memora://ask-ai');
  open = screen.getByRole('button', { name: '開く', exact: true });
  if (await open.isVisible()) await tapControl(open);
  await expect(screen.getByLabel('新しいチャット')).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toBeFocused();
  await expect(screen.getByTestId(rootTabs)).toHaveCount(0);
});
