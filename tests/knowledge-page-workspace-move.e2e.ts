import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl, tapTab } from './ui-helpers';

async function backToLibraryRoot(screen: any) {
  const options = screen.getByTestId('library.options');
  const back = screen.getByTestId('BackButton').first();
  for (let depth = 0; depth < 3 && !await options.isVisible(); depth++) {
    if (!await back.isVisible()) break;
    await tapControl(back);
  }
  await expect(options).toBeVisible();
}

async function createFolder(screen: any, name: string) {
  await tapTab(screen, 'ライブラリ');
  await backToLibraryRoot(screen);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await screen.getByPlaceholder('例：開発定例会').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
}

async function openFolder(screen: any, name: string) {
  await tapTab(screen, 'ライブラリ');
  await backToLibraryRoot(screen);
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + name + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
}

test('a page moves between workspaces from its detail', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const stamp = Date.now();
  const sourceProject = `E2E Move A ${stamp}`;
  const targetProject = `E2E Move B ${stamp}`;
  const title = `E2E移動ページ ${stamp}`;

  await createFolder(screen, sourceProject);
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: '追加', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'ノート', exact: true }));
  await expect(screen.getByText('資料を編集', { exact: true })).toBeVisible();
  await screen.getByPlaceholder('タイトル').fill(title);
  await screen.getByRole('textbox', { name: 'ページの本文', exact: true }).fill('移動の確認');
  await expect(screen.getByRole('button', { name: '完了', exact: true }).first()).toBeEnabled({ timeout: 20_000 });
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());
  const row = () => screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first();
  await expect(row()).toBeVisible();

  // Create the destination only after the page exists in the source folder.
  await createFolder(screen, targetProject);
  await openFolder(screen, sourceProject);
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).first());
  await tapControl(row());

  await tapControl(screen, screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: 'ワークスペースに移動', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: new RegExp('^' + targetProject) }).first());
  const confirmMove = screen.getByRole('button', { name: '変更', exact: true });
  if (await confirmMove.isVisible()) await tapControl(screen, confirmMove);
  await expect(screen.getByRole('button', { name: 'その他', exact: true })).toBeVisible();

  await openFolder(screen, targetProject);
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).first());
  await expect(row()).toBeVisible();

  await openFolder(screen, sourceProject);
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).first());
  await expect(row()).not.toBeVisible();
  await app.screenshot('page-workspace-move');
});
