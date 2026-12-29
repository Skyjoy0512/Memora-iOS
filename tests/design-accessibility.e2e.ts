import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { focusComposer, launchMemora, openSidebarSearch, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

// Also run with the dedicated simulator's system text size set to Accessibility
// XXXL using agent-device settings. No fixed font override is injected in-app.
test('design: mention controls remain below navigation and above native input', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'Ask AI');
  const input = await focusComposer(screen);
  await input.pressSequentially('@file');
  await expect(input).toHaveValue('@file');
  const close = screen.getByLabel('候補を閉じる');
  await expect(close).toBeVisible();
  const fileSearch = screen.getByRole('button', { name: 'ファイル・記録の検索、利用可能', exact: true });
  if (!await fileSearch.isVisible()) {
    const menu = screen.getByTestId('ai.mention.candidates').first();
    const menuBox = await menu.boundingBox();
    const closeBox = await close.boundingBox();
    const inputBox = await input.boundingBox();
    if (!menuBox) throw new Error('mention candidate popover has no frame');
    if (!closeBox) throw new Error('mention close control has no frame');
    if (!inputBox) throw new Error('mention input has no frame');
    const top = closeBox.y + closeBox.height + 8;
    const fromY = Math.min(menuBox.y + menuBox.height, inputBox.y) - 8;
    if (fromY - top < 16) {
      throw new Error(`mention candidate popover has only ${fromY - top}pt of scroll travel`);
    }
    const x = menuBox.x + menuBox.width / 2;
    for (let attempt = 0; attempt < 3; attempt++) {
      if (await fileSearch.isVisible()) break;
      await screen.swipe({ from: { x, y: fromY }, to: { x, y: top }, duration: 500 });
    }
  }
  await expect(fileSearch).toBeVisible();
  const settledLayout = async () => {
    const closeBox = await close.boundingBox();
    const inputBox = await input.boundingBox();
    if (closeBox && inputBox && closeBox.y > 108 && closeBox.y + closeBox.height < inputBox.y
        && closeBox.width >= 44 && closeBox.height >= 44) return 'clear';
    return JSON.stringify({ closeBox, inputBox });
  };
  await expect.poll(settledLayout).toBe('clear');
  await app.screenshot('mention-layout');
  // The same layout holds in dark appearance.
  await device.setAppearance('dark');
  await expect.poll(settledLayout).toBe('clear');
  await app.screenshot('mention-layout-dark');
  await device.setAppearance('light');
  await tapControl(screen, close);
  await expect(close).not.toBeVisible();
  // With a hardware keyboard attached the soft keyboard has no node; the field
  // staying focused is the behaviour that matters.
  await expect(input).toBeFocused();
  await tapControl(screen, input).catch(() => {});
  await input.fill('');
});

test('design: the composer keeps 44pt controls and clears the tab row', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'Ask AI');
  const input = screen.getByTestId('ai.composer.input');
  await expect(input).toBeVisible();
  const attach = screen.getByRole('button', { name: 'チャットに追加', exact: true });
  await expect(attach).toBeVisible();
  const attachBox = await attach.boundingBox();
  if (!attachBox) throw new Error('collapsed composer attachment has no frame');
  expect(attachBox.width).toBeGreaterThanOrEqual(44);
  expect(attachBox.height).toBeGreaterThanOrEqual(44);
  await expect(screen.getByRole('button', { name: '音声で入力', exact: true })).toHaveCount(0);
  const field = await input.boundingBox();
  const tab = await screen.getByTestId('root.tab.files').boundingBox();
  if (!field || !tab) throw new Error('composer or tab row has no frame');
  expect(field.y + field.height).toBeLessThan(tab.y);
  await device.setAppearance('dark');
  await expect(input).toBeVisible();
  await app.screenshot('composer-touch-targets-dark');
  await focusComposer(screen);
  const dictate = screen.getByRole('button', { name: '音声で入力', exact: true });
  await expect(dictate).toBeVisible();
  const dictateBox = await dictate.boundingBox();
  if (!dictateBox) throw new Error('expanded composer dictation has no frame');
  expect(dictateBox.width).toBeGreaterThanOrEqual(44);
  expect(dictateBox.height).toBeGreaterThanOrEqual(44);
  await device.setAppearance('light');
});

test('design: toolbar search clears without dismissing input and cancels back to tabs', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSidebarSearch(screen);
  const input = screen.getByRole('textbox').first();
  await expect(input).toBeFocused();
  await tapControl(screen, input).catch(() => {});
  await input.fill('DesignSearch');
  const clear = screen.getByLabel('検索語を消去');
  await expect(clear).toBeVisible();
  const box = await clear.boundingBox();
  if (!box) throw new Error('search clear has no frame');
  expect(box.width).toBeGreaterThanOrEqual(44);
  expect(box.height).toBeGreaterThanOrEqual(44);
  await tapControl(screen, clear);
  // XCTest exposes an empty native field's placeholder as its AX value.
  await expect(input).not.toHaveValue('DesignSearch');
  await expect(clear).not.toBeVisible();
  await expect(input).toBeFocused();
  await app.screenshot('search-clear');
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tapTab(screen, 'ライブラリ');
});
