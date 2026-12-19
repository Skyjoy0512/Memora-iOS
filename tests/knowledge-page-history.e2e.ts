import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl, tapTab } from './ui-helpers';

async function createFolder(screen: any, name: string) {
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await screen.getByPlaceholder('例：開発定例会').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
}

test('a page keeps its previous version and can restore it', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const stamp = Date.now();
  const title = `E2E履歴ページ ${stamp}`;

  await tapTab(screen, 'ライブラリ');
  await createFolder(screen, `E2E History ${stamp}`);
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: '追加', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'ノート', exact: true }));
  await expect(screen.getByText('資料を編集', { exact: true })).toBeVisible();
  await screen.getByPlaceholder('タイトル').fill(title);
  const body = screen.getByRole('textbox', { name: 'ページの本文', exact: true });
  await body.fill('最初の版');
  await expect(screen.getByRole('button', { name: '完了', exact: true }).first()).toBeEnabled({ timeout: 20_000 });
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());

  const row = () => screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first();
  await expect(row()).toBeVisible();
  await tapControl(row());
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: '編集', exact: true }));
  const editBody = screen.getByRole('textbox', { name: 'ページの本文', exact: true });
  await editBody.fill('二番目の版');
  await expect(screen.getByRole('button', { name: '完了', exact: true }).first()).toBeEnabled({ timeout: 20_000 });
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());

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
