import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, selectLibrarySection, tapControl, tapTab } from './ui-helpers';

async function createProject(screen: any, name: string) {
  await tapTab(screen, 'ライブラリ');
  const back = screen.getByTestId('BackButton');
  if (await back.isVisible()) await tapControl(screen, back);
  await selectLibrarySection(screen, 'プロジェクト');
  const create = screen.getByRole('button', { name: 'プロジェクトを作成', exact: true }).first();
  if (await create.isVisible()) {
    await tapControl(screen, create);
  } else {
    await tapControl(screen, screen.getByLabel('プロジェクトの表示オプション', { exact: true }).first());
    await tapControl(screen, screen.getByRole('button', { name: 'プロジェクトを作成', exact: true }).first());
  }
  await screen.getByPlaceholder('例：新規アプリ').fill(name);
  await tapControl(screen, screen.getByRole('button', { name: '作成' }));
  await expect(screen.getByRole('button', { name: 'ソース', exact: true, selected: true })).toBeVisible();
}

async function openProject(screen: any, name: string) {
  await selectLibrarySection(screen, 'プロジェクト');
  await tapControl(screen, screen.getByRole('button', { name: new RegExp('^' + name) }).first());
  await expect(screen.getByRole('button', { name: 'ソース', exact: true, selected: true })).toBeVisible();
}

test('a page moves between workspaces from its detail', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const stamp = Date.now();
  const sourceProject = `E2E Move A ${stamp}`;
  const targetProject = `E2E Move B ${stamp}`;
  const title = `E2E移動ページ ${stamp}`;

  await createProject(screen, sourceProject);
  await tapControl(screen, screen.getByRole('button', { name: '成果物', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '新しいページ', exact: true }).first());
  await expect(screen.getByText('資料を編集', { exact: true })).toBeVisible();
  await screen.getByPlaceholder('タイトル').fill(title);
  await screen.getByRole('textbox', { name: 'ページの本文', exact: true }).fill('移動の確認');
  await expect(screen.getByRole('button', { name: '完了', exact: true }).first()).toBeEnabled({ timeout: 20_000 });
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());
  await expect(screen.getByRole('button', { name: new RegExp('^' + title + '、資料'), }).first()).toBeVisible();

  // Create the destination only after the page exists in the source workspace.
  await createProject(screen, targetProject);
  const back = screen.getByTestId('BackButton');
  if (await back.isVisible()) await tapControl(screen, back);
  await selectLibrarySection(screen, 'ファイル');
  await tapControl(screen, screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first());

  await tapControl(screen, screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: 'ワークスペースに移動', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: new RegExp('^' + targetProject) }).first());
  await expect(screen.getByRole('button', { name: 'その他', exact: true })).toBeVisible();

  await tapControl(screen, screen.getByTestId('BackButton'));
  await openProject(screen, targetProject);
  await tapControl(screen, screen.getByRole('button', { name: '成果物', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + title + '、資料') }).first()).toBeVisible();

  await tapControl(screen, screen.getByTestId('BackButton'));
  await openProject(screen, sourceProject);
  await tapControl(screen, screen.getByRole('button', { name: '成果物', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + title + '、資料') })).not.toBeVisible();
  await app.screenshot('page-workspace-move');
});
