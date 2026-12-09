import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, selectLibrarySection, tapControl, tapTab } from './ui-helpers';

async function popToProjectsRoot(screen: any) {
  await tapTab(screen, 'プロジェクト');
  const back = screen.getByTestId('BackButton');
  // A project detail is one pop below the list; another tap during the pop
  // animation would hit the list's own back target.
  if (await back.isVisible()) await tapControl(screen, back);
}

async function createProject(screen: any, name: string) {
  await popToProjectsRoot(screen);
  const create = screen.getByRole('button', { name: 'プロジェクトを作成', exact: true }).first();
  if (await create.isVisible()) {
    await tapControl(screen, create);
  } else {
    await tapControl(screen, screen.getByLabel('プロジェクトの表示オプション', { exact: true }).first());
    await tapControl(screen, screen.getByRole('button', { name: 'プロジェクトを作成', exact: true }).first());
  }
  await screen.getByPlaceholder('例：新規アプリ').fill(name);
  await tapControl(screen, screen.getByRole('button', { name: '作成' }));
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
}

async function openProject(screen: any, name: string) {
  await popToProjectsRoot(screen);
  await tapControl(screen, screen.getByRole('button', { name: new RegExp('^' + name) }).first());
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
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
  // A page made inside the project belongs to that project, so it is opened
  // from the workspace rather than the Library's ordinary list.
  await openProject(screen, sourceProject);
  await tapControl(screen, screen.getByRole('button', { name: '成果物', exact: true }));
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
