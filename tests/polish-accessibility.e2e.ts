import { execFileSync } from 'node:child_process';
import { dirname, resolve } from 'node:path';
import { realpathSync } from 'node:fs';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { seedSummaryFixture } from './summary-fixture-helpers';
import { scrollToControl, tapControl, tapTab } from './ui-helpers';

test('transcript and purpose catalogs remain usable at largest Dynamic Type', { timeout: 240_000 }, async ({ app, device, screen }) => {
  const { database, identity } = await seedSummaryFixture(app, device, screen);
  const match = database.match(/\/CoreSimulator\/Devices\/([a-f0-9-]{36})\/data\/Containers\/Data\/Application\//i);
  if (!match) throw new Error('Cannot identify isolated simulator');
  const id = match[1];
  const container = execFileSync('xcrun', ['simctl', 'get_app_container', id, identity.bundleId!, 'data'], { encoding: 'utf8' }).trim();
  expect(realpathSync(container)).toBe(realpathSync(resolve(dirname(database), '../../..')));
  const size = (...args: string[]) => execFileSync('xcrun', ['simctl', 'ui', id, 'content_size', ...args], { encoding: 'utf8' }).trim();
  const previous = size();
  if (!/^(extra-small|small|medium|large|extra-large|extra-extra-large|extra-extra-extra-large|accessibility-medium|accessibility-large|accessibility-extra-large|accessibility-extra-extra-large|accessibility-extra-extra-extra-large)$/.test(previous)) throw new Error('Unknown text size');
  try {
    size('accessibility-extra-extra-extra-large');
    await tapControl(screen.getByRole('button', { name: /表示する項目/ }).first());
    await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }).last());
    const segment = screen.getByRole('button', { name: /予算は10万円ではなく12万円です。/ });
    const composerBeforeSearch = await screen.getByTestId('ai.composer.input').boundingBox();
    if (!composerBeforeSearch) throw new Error('Missing record composer frame');
    // At AX XXXL the header and picker are several screens tall; scroll until
    // the transcript row is visible above the floating composer.
    for (let attempt = 0; attempt < 12 && !(await segment.isVisible()); attempt++) {
      await screen.swipe({ from: { x: 215, y: 690 }, to: { x: 215, y: 320 }, duration: 500 });
    }
    await expect(segment).toBeVisible();
    const segmentBox = await segment.boundingBox();
    if (!segmentBox || segmentBox.y >= composerBeforeSearch.y) {
      throw new Error('Transcript segment is hidden behind the composer');
    }
    await device.setAppearance('dark');
    await app.screenshot('transcript-largest-dark');
    await tapControl(screen.getByTestId('BackButton'));
    await tapTab(screen, 'マーケットプレイス');
    await expect(screen.getByRole('button', { name: /表示する項目/ }).first()).toBeVisible();
    const query = screen.getByTestId('collection.search.input');
    await tapControl(screen, query).catch(() => {});
    await query.fill('復習クイズ');
    await tapControl(screen.getByTestId('Search'));
    await tapControl(screen.getByTestId('marketplace.catalog.skill:study-quiz').first());
    const use = screen.getByTestId('marketplace.detail.useSkill');
    await expect(use).toBeVisible();
    const box = await use.boundingBox();
    if (!box) throw new Error('Missing primary action');
    expect(box.height).toBeGreaterThanOrEqual(44);
    await app.screenshot('learning-skill-largest-dark');
    await tapControl(use);
    await expect(screen.getByTestId('ai.composer.input')).toHaveValue('[@復習クイズ] ');
  } finally {
    size(previous);
    await device.setAppearance('light');
  }
});
