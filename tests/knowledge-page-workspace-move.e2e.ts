import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { createPageAndFileInFolder, launchMemora, tapControl, tapTab } from './ui-helpers';

async function backToLibraryRoot(screen: any) {
  const options = screen.getByTestId('library.options');
  for (let depth = 0; depth < 4; depth++) {
    // A tab tap can briefly expose a partial accessibility snapshot; wait for
    // either the Library root or the pushed screen's back button to settle.
    for (let attempt = 0; attempt < 40; attempt++) {
      if (await options.isVisible().catch(() => false)) {
        await expect(options).toBeVisible();
        return;
      }
      const back = screen.getByTestId('BackButton').first();
      if (await back.isVisible().catch(() => false)) break;
      await new Promise(resolve => { setTimeout(resolve, 250); });
    }
    const back = screen.getByTestId('BackButton').first();
    if (await options.isVisible().catch(() => false)) {
      await expect(options).toBeVisible();
      return;
    }
    await expect(back).toBeVisible();
    await tapControl(screen, back);
    await expect.poll(async () => await options.count(), { timeout: 5_000 }).toBeGreaterThan(0);
  }
  await expect(options).toBeVisible();
}

async function createFolder(screen: any, name: string) {
  await tapTab(screen, 'ライブラリ');
  await backToLibraryRoot(screen);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(name);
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
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await createPageAndFileInFolder(screen, sourceProject, title, '移動の確認');
  const row = () => screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first();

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
