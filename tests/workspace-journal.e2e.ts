import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openFolderAddMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';

async function createFolder(screen: any, name = 'E2E Workspace') {
  await tapTab(screen, 'ライブラリ');
  const options = screen.getByTestId('library.options');
  if (!await options.isVisible()) {
    const back = screen.getByTestId('BackButton').first();
    if (await back.isVisible()) await tapControl(back);
  }
  await tapControl(options);
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(name);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
}

async function selectWorkspaceTab(screen: any, title: string) {
  await tapControl(screen, screen.getByRole('button', { name: title, exact: true }));
  await expect(screen.getByRole('button', { name: title, exact: true, selected: true })).toBeVisible();
}

async function closeKeyboard(screen: any) {
  for (const label of ['キーボードを閉じる', '完了']) {
    const control = screen.getByRole('button', { name: label, exact: true }).first();
    if (await control.isVisible()) { await tapControl(control); break; }
  }
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
}

test('the folder workspace shows files, chat and artifacts tabs with a shared composer', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await createFolder(screen);

  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await selectWorkspaceTab(screen, 'ファイル');
  await expect(screen.getByText('ファイルはまだありません', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
  await app.screenshot('workspace-empty-files');

  await selectWorkspaceTab(screen, 'チャット');
  await expect(screen.getByTestId('folder.chat.empty')).toBeVisible();
  await expect(screen.getByTestId('folder.chat.suggestions')).toHaveCount(0);
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
  await app.screenshot('workspace-empty-chat');

  await selectWorkspaceTab(screen, '成果物');
  await expect(screen.getByRole('button', { name: 'AIに作ってもらう', exact: true }).first()).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
  await app.screenshot('workspace-empty-artifacts');
  // The older per-kind tabs are gone; every item shares the folder's Files list.
  for (const label of ['ソース', '記録', '資料', '参考資料', '画像']) {
    await expect(screen.getByRole('button', { name: label, exact: true })).not.toBeVisible();
  }
});

test('the folder workspace stays legible in dark appearance', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await device.setAppearance('dark');
  try {
    await createFolder(screen);
    await expect(screen.getByText('ファイルはまだありません', { exact: true })).toBeVisible();
    await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
    await selectWorkspaceTab(screen, 'チャット');
    await expect(screen.getByTestId('folder.chat.empty')).toBeVisible();
    await expect(screen.getByTestId('folder.chat.suggestions')).toHaveCount(0);
    await selectWorkspaceTab(screen, '成果物');
    await expect(screen.getByText('成果物はまだありません', { exact: true })).toBeVisible();
    await expect(screen.getByRole('button', { name: '画像', exact: true })).not.toBeVisible();
    await app.screenshot('workspace-empty-artifacts-dark');
  } finally {
    await device.setAppearance('light');
  }
});

test('a source added in the folder stays in the files tab', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await createFolder(screen);
  await selectFolderSection(screen, 'ファイル');

  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノートを書く', exact: true }));
  const title = 'E2E source ' + Date.now();
  await tapControl(screen, screen.getByRole('textbox', { name: 'タイトル', exact: true })).catch(() => {});
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill(title);
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  // UITextView can hold a caret without exposing AX focus, and its centre can
  // sit under the keyboard at a 393 pt width. Enter from the visible top-left
  // and verify the stored text instead of the focus flag.
  await body.tap({ position: { x: 12, y: 12 } });
  await body.pressSequentially('端末内にだけ保存する参考資料の本文です。');
  await expect(body).toHaveValue('端末内にだけ保存する参考資料の本文です。');
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first()).toBeVisible({ timeout: 60_000 });

  await selectWorkspaceTab(screen, 'チャット');
  await expect(screen.getByTestId('folder.chat.suggestions')).toBeVisible();
  const suggestion = screen.getByTestId('folder.chat.suggestion.0');
  await expect(suggestion).toBeVisible();
  const suggestionText = 'この資料の要点をまとめて';
  await tapControl(suggestion);
  await expect(screen.getByTestId('ai.composer.input')).toHaveValue(suggestionText);
  await expect(screen.getByTestId('folder.chat.suggestions')).toHaveCount(0);
  // Staging a suggestion must not create an empty conversation. Returning to
  // Chat with the staged draft still shows no chat rows or prompts.
  await selectWorkspaceTab(screen, 'ファイル');
  await expect(screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first()).toBeVisible();
  await selectWorkspaceTab(screen, 'チャット');
  await expect(screen.getByTestId('folder.chat.suggestions')).toHaveCount(0);
  await expect(screen.getByText('新しいチャット', { exact: true })).toHaveCount(0);
  await selectWorkspaceTab(screen, 'ファイル');
  // A folder-only source is not shown in the Library's ordinary list.
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await expect(screen.getByText(title, { exact: true })).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }));
  const query = screen.getByTestId('collection.search.input');
  await expect(query).toBeVisible();
  await tapControl(query);
  await expect(query).toBeFocused();
  await tapControl(screen, query).catch(() => {});
  await query.fill(title);
  await expect(screen.getByText(title).first()).toBeVisible();
});

test('the library options create a folder and expose file views', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  for (const item of ['新しいフォルダ', '新しいページ', 'すべてのファイル', '未分類']) {
    await expect(screen.getByRole('button', { name: item, exact: true }).first()).toBeVisible();
  }
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill('E2E Folder Options');
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await expect(screen.getByText('E2E Folder Options', { exact: true }).first()).toBeVisible();
});

test('the folder intake offers enabled source entries', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await createFolder(screen);

  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  for (const item of ['ノートを書く', 'リンクを貼る', 'ファイルを選ぶ', '写真を選ぶ', 'ライブラリから選ぶ', '録音する']) {
    await expect(screen.getByRole('button', { name: item, exact: true })).toBeVisible();
  }
  await tapControl(screen.getByRole('button', { name: 'ライブラリから選ぶ', exact: true }));
  await expect(screen.getByText('ライブラリから追加', { exact: true }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: '追加（0件）', exact: true })).toBeDisabled();
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }));
  await expect(screen.getByRole('button', { name: 'ノートを書く', exact: true })).toBeVisible();
});
