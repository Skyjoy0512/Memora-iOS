import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl, tapTab } from './ui-helpers';

/// Creates a fresh folder and lands on its workspace, so the page and its URL
/// live only in this test's simulator data.
async function createFolder(screen: any, name: string) {
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await screen.getByPlaceholder('例：開発定例会').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
}

test('a URL-only page autosaves and reads back as a link card', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await createFolder(screen, 'E2E URL page ' + randomUUID().slice(0, 8));

  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: '追加', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'ノート', exact: true }));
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
  const row = screen.getByRole('button', { name: /^新しいページ、/ }).first();
  await expect(row).toBeVisible();
  await tapControl(row);
  const link = screen.getByRole('link', { name: /example\.org/ }).first();
  await expect(link).toBeVisible({ timeout: 25_000 });
  await app.screenshot('page-url-card');
});
