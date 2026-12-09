import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, selectLibrarySection, tapControl, tapTab } from './ui-helpers';

/// Creates a fresh project and lands on its workspace, so the page and its URL
/// live only in this test's simulator data.
async function createProject(screen: any) {
  await tapTab(screen, 'ライブラリ');
  const back = screen.getByTestId('BackButton');
  if (await back.isVisible()) await tapControl(screen, back);
  await selectLibrarySection(screen, 'プロジェクト');
  await tapControl(screen, screen.getByRole('button', { name: 'プロジェクトを作成' }).first());
  await screen.getByPlaceholder('例：新規アプリ').fill('E2E URL page');
  await tapControl(screen, screen.getByRole('button', { name: '作成' }));
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
}

test('a URL-only page autosaves and reads back as a link card', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await createProject(screen);

  await tapControl(screen, screen.getByRole('button', { name: '成果物', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '新しいページ', exact: true }).first());
  await expect(screen.getByText('資料を編集', { exact: true })).toBeVisible();

  // The page body is saved without tapping 保存. Once the autosave commits, the
  // toolbar offers 完了 instead of the pending-save control.
  const body = screen.getByRole('textbox', { name: 'ページの本文', exact: true });
  await body.fill('https://example.org/');
  await expect(screen.getByRole('button', { name: '完了', exact: true }).first()).toBeEnabled({ timeout: 20_000 });
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());

  // Back on the artifacts tab, open the saved page. The stored body must be the
  // URL, and the reading view must turn it into one link target (the fetched
  // card or its compact fallback), never a reverted or empty body.
  await expect(screen.getByRole('button', { name: /^新しいページ、資料/ }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: /^新しいページ、資料/ }).first());
  const link = screen.getByRole('link', { name: /example\.org/ }).first();
  await expect(link).toBeVisible({ timeout: 25_000 });
  await app.screenshot('page-url-card');

});
