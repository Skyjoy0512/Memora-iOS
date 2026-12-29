import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { createPageAndFileInFolder, finishDocumentEditor, launchMemora, tapControl, tapTab } from './ui-helpers';

async function createFolder(screen: any, name: string) {
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
}

test('a page keeps its previous version and can restore it', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const stamp = Date.now();
  const title = `E2E履歴ページ ${stamp}`;

  await tapTab(screen, 'ライブラリ');
  const folderName = `E2E History ${stamp}`;
  await createFolder(screen, folderName);
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await createPageAndFileInFolder(screen, folderName, title, '最初の版');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + folderName + '、') }).first());
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).first());

  const row = () => screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first();
  await expect(row()).toBeVisible();
  await tapControl(row());
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: '編集', exact: true }));
  const editBody = screen.getByRole('textbox', { name: 'ページの本文', exact: true });
  await tapControl(screen, editBody).catch(() => {});
  await editBody.fill('二番目の版');
  await expect(screen.getByRole('button', { name: '完了', exact: true }).first()).toBeEnabled({ timeout: 20_000 });
  await finishDocumentEditor(screen);

  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: '変更履歴', exact: true }));
  const revision = screen.getByRole('button', { name: /最初の版/ }).first();
  await expect(revision).toBeVisible();
  await tapControl(revision);
  await expect(screen.getByText('最初の版', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'この版に戻す', exact: true }));
  await tapControl(screen.getByRole('button', { name: '戻す', exact: true }));
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await expect(screen.getByText('最初の版', { exact: true }).first()).toBeVisible();
  await app.screenshot('page-history-restored');
});
