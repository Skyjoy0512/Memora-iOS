import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { finishDocumentEditor, launchMemora, openFolderAddMenu, tapControl, tapTab } from './ui-helpers';

async function createFolder(screen: any, name: string) {
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await screen.getByPlaceholder('フォルダ名').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
}

async function addTextMemo(screen: any, title: string, bodyText: string) {
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノートを書く', exact: true }));
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill(title);
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await tapControl(screen, body);
  await body.pressSequentially(bodyText);
  for (const label of ['キーボードを閉じる', '完了']) {
    const control = screen.getByRole('button', { name: label, exact: true }).first();
    if (await control.isVisible()) { await tapControl(control); break; }
  }
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + title) }).first()).toBeVisible({ timeout: 60_000 });
}

// Library visibility is a display rule, not an access rule. A source captured
// inside a folder/project stays out of the ordinary Library list, remains
// searchable, and returns to the Library when its folder is deleted.
test('project-only sources stay out of the Library list, remain searchable and return on delete', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const project = 'Visibility-' + randomUUID().slice(0, 8);
  const title = 'Project only note ' + randomUUID().slice(0, 8);

  await createFolder(screen, project);
  await addTextMemo(screen, title, 'プロジェクト専用の本文です。');
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await expect(screen.getByText(title, { exact: true })).not.toBeVisible();

  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }));
  const query = screen.getByTestId('collection.search.input');
  await expect(query).toBeFocused();
  await new Promise(resolve => { setTimeout(resolve, 500); });
  await query.pressSequentially(title);
  await expect(query).toHaveValue(title);
  await expect(screen.getByRole('button', { name: new RegExp('^' + title) }).first()).toBeVisible();
  await tapControl(screen.getByTestId('collection.search.cancel'));

  await tapControl(screen.getByLabel(`${project}の操作`).first());
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await expect(screen.getByText(project, { exact: true })).toHaveCount(0);

  // Deleting the folder returns its project-only source to the Library.
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }));
  const returnedSearch = screen.getByTestId('collection.search.input');
  await expect(returnedSearch).toBeFocused();
  await new Promise(resolve => { setTimeout(resolve, 500); });
  await returnedSearch.pressSequentially(title);
  await expect(returnedSearch).toHaveValue(title);
  await expect(screen.getByRole('button', { name: new RegExp('^' + title) }).first()).toBeVisible({ timeout: 30_000 });
  await app.screenshot('library-returned-project-source');
});

test('a Library page stays in the Library after it is added to a project', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const project = 'Library add ' + randomUUID().slice(0, 8);
  const page = 'Library page ' + randomUUID().slice(0, 8);

  await createFolder(screen, project);
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();

  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいページ', exact: true }));
  await expect(screen.getByText('文書を編集', { exact: true })).toBeVisible();
  const pageTitle = screen.getByPlaceholder('タイトル');
  await tapControl(screen, pageTitle).catch(() => {});
  await pageTitle.fill(page);
  const pageBody = screen.getByRole('textbox', { name: 'ページの本文', exact: true });
  await pageBody.fill('ライブラリに残るページ本文');
  await finishDocumentEditor(screen);

  // The editor sheet can still be dismissing; retry until search is on screen.
  const search = screen.getByTestId('collection.search.input');
  for (let attempt = 0; attempt < 4 && !(await search.isVisible().catch(() => false)); attempt++) {
    const searchButton = screen.getByRole('button', { name: 'ライブラリを検索', exact: true });
    if (await searchButton.isVisible().catch(() => false)) await searchButton.tap();
    await new Promise(resolve => setTimeout(resolve, 350));
  }
  await expect(search).toBeVisible();
  await expect(search).toBeFocused();
  await new Promise(resolve => { setTimeout(resolve, 500); });
  await search.pressSequentially(page);
  await expect(search).toHaveValue(page);
  const row = screen.getByRole('button', { name: new RegExp('^' + page) }).first();
  await expect(row).toBeVisible();
  await row.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: 'フォルダに追加', exact: true }));
  await tapControl(screen.getByRole('button', { name: new RegExp('^(?:フォルダ、)?' + project) }).first());
  await expect(row).toBeVisible();
  await tapControl(screen.getByTestId('collection.search.cancel'));

  await tapControl(screen.getByRole('button', { name: new RegExp('^' + project + '、') }).first());
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }));
  await expect(screen.getByText(page, { exact: true }).first()).toBeVisible();
  await app.screenshot('library-page-filed-still-in-library');
});
