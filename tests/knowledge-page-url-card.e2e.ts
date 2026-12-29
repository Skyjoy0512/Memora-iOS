import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { createPageAndFileInFolder, launchMemora, tapControl, tapTab } from './ui-helpers';

/// Creates a fresh folder and lands on its workspace, so the page and its URL
/// live only in this test's simulator data.
async function createFolder(screen: any, name: string) {
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
}

test('a URL-only page autosaves and reads back as a link card', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const folderName = 'E2E URL page ' + randomUUID().slice(0, 8);
  const title = 'E2E URL Page ' + randomUUID().slice(0, 8);
  await createFolder(screen, folderName);
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await createPageAndFileInFolder(screen, folderName, title, 'https://example.org/');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + folderName + '、') }).first());
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).first());

  // Open the saved page. The stored body must be the URL, and the reading view
  // must turn it into one link target (the fetched card or its compact
  // fallback), never a reverted or empty body.
  const row = screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first();
  await expect(row).toBeVisible();
  await tapControl(row);
  const link = screen.getByRole('link', { name: /example\.org/ }).first();
  await expect(link).toBeVisible({ timeout: 25_000 });
  await app.screenshot('page-url-card');
});
