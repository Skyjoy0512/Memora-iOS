import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, scrollToControl, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase } from './sqlite-fixture-helpers';

// System text size is changed only for this test and restored in finally. Run
// on the dedicated 393 pt simulator for the responsive matrix and in Full E2E
// on the standard simulator. No fixed in-app font override is used.
test('AX XXXL wraps settings values below titles and keeps folder overview usable', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const marker = 'AX-' + randomUUID().slice(0, 8);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const match = database.match(/\/CoreSimulator\/Devices\/([a-f0-9-]{36})\/data\/Containers\/Data\/Application\//i);
  if (!match) throw new Error('Cannot identify isolated simulator');
  const id = match[1];
  const size = (...args: string[]) => execFileSync('xcrun', ['simctl', 'ui', id, 'content_size', ...args], { encoding: 'utf8' }).trim();
  const previous = size();
  if (!/^(extra-small|small|medium|large|extra-large|extra-extra-large|extra-extra-extra-large|accessibility-medium|accessibility-large|accessibility-extra-large|accessibility-extra-extra-large|accessibility-extra-extra-extra-large)$/.test(previous)) {
    throw new Error('Unknown text size; refusing to alter it');
  }
  try {
    size('accessibility-extra-extra-extra-large');
    await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
    const header = screen.getByTestId('folder.workspace.headerTitle').first();
    await expect(header).toBeVisible();
    const headerBox = await header.boundingBox();
    if (!headerBox) throw new Error('Missing overview header frame');
    expect(headerBox.x).toBeGreaterThanOrEqual(0);
    expect(headerBox.x + headerBox.width).toBeLessThanOrEqual(440);
    await app.screenshot('ax-folder-overview-393');

    await tapControl(screen.getByTestId('BackButton').first());
    await expect(screen.getByTestId('library.options')).toBeVisible();
    await tapControl(screen.getByLabel('メニュー').first());
    await tapControl(screen.getByTestId('sidebar.settings'));
    await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
    const row = screen.getByTestId('settings.category.transcription');
    await scrollToControl(screen, row);
    const title = screen.getByText('文字起こし', { exact: true }).first();
    const value = screen.getByText('日本語', { exact: true }).first();
    await expect(title).toBeVisible();
    await expect(value).toBeVisible();
    const titleBox = await title.boundingBox();
    const valueBox = await value.boundingBox();
    if (!titleBox || !valueBox) throw new Error('Missing settings value frames');
    expect(valueBox.y).toBeGreaterThanOrEqual(titleBox.y + titleBox.height - 2);
    expect(valueBox.x + valueBox.width).toBeLessThanOrEqual(440);
    await app.screenshot('ax-settings-values-393');
    await scrollToControl(screen, screen.getByTestId('settings.category.about'));
    await expect(screen.getByTestId('settings.category.about')).toBeVisible();
    await app.screenshot('ax-settings-bottom-393');
  } finally {
    size(previous);
  }
});
