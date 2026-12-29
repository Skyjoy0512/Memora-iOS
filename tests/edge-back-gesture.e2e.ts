import { randomUUID } from 'node:crypto';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl, tapTab } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('edge swipe back returns from a folder, cancels safely and keeps working', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByTestId('library.options')).toBeVisible();

  // At the Library root the edge drag opens the drawer instead of popping a screen.
  await screen.swipe({ from: { x: 2, y: 360 }, to: { x: 180, y: 360 }, duration: 500 });
  await expect(screen.getByTestId('sidebar.settings')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'メニューを閉じる', exact: true }));
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();

  const marker = 'Edge-' + randomUUID().slice(0, 8);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();

  // Two stacked screens survive an appearance redraw of the lower screen: the
  // lower screen must not steal the top screen's edge-pop delegate.
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: '関連タスク', exact: true }));
  await expect(screen.getByText('関連タスク', { exact: true }).last()).toBeVisible();
  await expect(screen.getByText('未完了の関連タスクはありません', { exact: true })).toBeVisible();
  await device.setAppearance('dark');
  await new Promise(resolve => { setTimeout(resolve, 600); });
  await device.setAppearance('light');
  await new Promise(resolve => { setTimeout(resolve, 600); });
  await screen.swipe({ from: { x: 2, y: 360 }, to: { x: 240, y: 360 }, duration: 550 });
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await expect(screen.getByText('未完了の関連タスクはありません', { exact: true })).not.toBeVisible();

  // A full leading-edge swipe pops the folder back to Library.
  await screen.swipe({ from: { x: 2, y: 360 }, to: { x: 240, y: 360 }, duration: 550 });
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await expect(screen.getByTestId('folder.workspace.sections')).not.toBeVisible();

  // A short edge drag cancels midway and leaves the folder open.
  const folder = () => screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first();
  await tapControl(folder());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await screen.swipe({ from: { x: 2, y: 360 }, to: { x: 30, y: 360 }, duration: 450 });
  await new Promise(resolve => { setTimeout(resolve, 500); });
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await screen.swipe({ from: { x: 2, y: 360 }, to: { x: 240, y: 360 }, duration: 550 });
  await expect(screen.getByTestId('library.options')).toBeVisible();

  // The gesture still works after the cancelled attempt.
  await tapControl(folder());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();
});
