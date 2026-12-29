import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openFolderAddMenu, requireRootMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';

// Note entry uses only local storage and local text extraction.
test('a note is saved, extracted, listed as text and restored after restart', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const marker = 'NoteEntry-' + randomUUID().slice(0, 8);
  const bodyText = `検証用のノート本文 ${marker}。この文は端末内にだけ保存されます。`;

  async function createFolder() {
    await tapTab(screen, 'ライブラリ');
    await tapControl(screen.getByTestId('library.options'));
    await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
    await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
    await screen.getByPlaceholder('フォルダ名').fill(marker);
    await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
    await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
    await selectFolderSection(screen, 'ファイル');
  }

  async function closeKeyboard() {
    for (const label of ['キーボードを閉じる', '完了']) {
      const control = screen.getByRole('button', { name: label, exact: true }).first();
      if (await control.isVisible()) { await tapControl(control); break; }
    }
    await expect(screen.getByRole('keyboard')).not.toBeVisible();
  }

  await createFolder();
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノートを書く', exact: true }));
  await expect(screen.getByLabel('資料を追加', { exact: true }).first()).toBeVisible();
  const title = screen.getByRole('textbox', { name: 'タイトル', exact: true });
  await tapControl(screen, title).catch(() => {});
  await title.fill(marker);
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await tapControl(screen, body);
  await expect(body).toBeFocused();
  await body.pressSequentially(bodyText);
  await closeKeyboard();
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + marker) }).first()).toBeVisible({ timeout: 60_000 });
  await app.screenshot('note-entry-saved');

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  const row = screen.getByRole('button', { name: new RegExp('^' + marker) }).first();
  await expect(row).toBeVisible();
  await tapControl(row);
  await expect(screen.getByText(marker, { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '本文', exact: true }));
  await expect(screen.getByText(bodyText, { exact: true })).toBeVisible({ timeout: 30_000 });
  await app.screenshot('note-entry-restored');
});
