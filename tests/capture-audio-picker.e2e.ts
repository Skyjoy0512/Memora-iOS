import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl } from './ui-helpers';

test('top-right audio picker cancellation preserves Library capture and native morph', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  try {
    for (const appearance of ['light', 'dark'] as const) {
      await device.setAppearance(appearance);
      await tapControl(screen.getByLabel('追加メニュー').first());
      await expect(screen.getByRole('button', { name: /^録音する(、|$)/ })).toBeVisible();
      await app.screenshot('audio-picker-capture-' + appearance);
      const importAudio = screen.getByRole('button', { name: /^音声を取り込む(、|$)/ });
      await tapControl(importAudio);
      await expect(screen.getByTestId('FullDocumentManagerViewControllerNavigationBar')).toBeVisible();
      const cancel = screen.getByRole('button', { name: /^(Cancel|キャンセル)$/ }).first();
      await tapControl(cancel);
      await expect(screen.getByTestId('FullDocumentManagerViewControllerNavigationBar')).not.toBeVisible();
      // The document picker can leave the driver on an empty scene after the
      // out-of-process sheet closes; reattach to the running app if polling
      // does not recover the window.
      const menuVisible = async () => await screen.getByLabel('メニュー').first().isVisible().catch(() => false);
      try {
        await expect.poll(menuVisible, { timeout: 5_000 }).toBe(true);
      } catch {
        await app.open();
        await expect.poll(menuVisible, { timeout: 10_000 }).toBe(true);
      }
      if (!(await importAudio.isVisible())) await tapControl(screen.getByLabel('追加メニュー').first());
      await expect(screen.getByRole('button', { name: /^録音する(、|$)/ })).toBeVisible();
      await expect(screen.getByText('インポートできませんでした', { exact: true })).not.toBeVisible();
      await tapControl(screen.getByRole('button', { name: /^ノートを追加(、|$)/ }));
      await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible();
      await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
      await expect(screen.getByTestId('root.tab.home')).toBeSelected();
    }
  } finally { await device.setAppearance('light'); }
});
