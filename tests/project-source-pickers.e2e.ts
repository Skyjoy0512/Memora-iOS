import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openFolderAddMenu, tapControl, tapTab } from './ui-helpers';

test('source native photo and file pickers cancel without losing the note text', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);

  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill('Picker-' + randomUUID().slice(0, 8));
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノートを書く', exact: true }));

  const title = screen.getByRole('textbox', { name: 'タイトル', exact: true });
  const draft = 'Picker draft ' + randomUUID();
  await tapControl(screen, title).catch(() => {});
  await title.fill(draft);
  // The sheet's outside-tap recognizer closes the keyboard from a static label.
  await screen.tapAt({ x: 220, y: 450 });
  await expect(screen.getByRole('keyboard')).not.toBeVisible();

  const cancel = screen.getByRole('button', { name: /^(Cancel|キャンセル)$/ }).first();
  const addAttachment = screen.getByLabel('資料を追加').first();
  await tapControl(addAttachment);
  await tapControl(screen.getByRole('button', { name: '写真を追加', exact: true }));
  // The temporary loading sheet also has Cancel, but the real picker replaces
  // it at a different position. Wait for the actual picker before tapping.
  await expect(screen.getByRole('tab', { name: '写真', exact: true })).toBeVisible();
  await expect(cancel).toBeVisible();
  await app.screenshot('source-native-photo-picker');
  await tapControl(cancel);
  await expect(title).toHaveValue(draft);

  await tapControl(addAttachment);
  await tapControl(screen.getByRole('button', { name: 'ファイルを追加', exact: true }));
  await expect(screen.getByTestId('FullDocumentManagerViewControllerNavigationBar')).toBeVisible();
  await expect(cancel).toBeVisible();
  await app.screenshot('source-native-file-picker');
  await tapControl(cancel);
  await expect(title).toHaveValue(draft);
  await expect(screen.getByText('保存しました。', { exact: true })).not.toBeVisible();
  await app.screenshot('source-picker-cancel-retains-input');
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
});
