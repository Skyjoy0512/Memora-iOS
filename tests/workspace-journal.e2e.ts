import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl, tapTab } from './ui-helpers';

/// Creates a fresh project and lands on its chat workspace.
async function createProject(screen: any) {
  await tapTab(screen, 'プロジェクト');
  await tapControl(screen.getByRole('button', { name: 'プロジェクトを作成' }).first());
  await screen.getByPlaceholder('例：新規アプリ').fill('E2E Workspace');
  await tapControl(screen.getByRole('button', { name: '作成' }));
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
}

async function selectWorkspaceTab(screen: any, title: string) {
  await tapControl(screen, screen.getByRole('button', { name: title, exact: true }));
  await expect(screen.getByRole('button', { name: title, exact: true, selected: true })).toBeVisible();
}

test('the workspace shows fixed chat, documents and sources tabs with a shared composer', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await createProject(screen);

  await expect(screen.getByRole('button', { name: '新しいチャット', exact: true }).first()).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
  await app.screenshot('workspace-empty-chat');

  await selectWorkspaceTab(screen, '成果物');
  await expect(screen.getByRole('button', { name: '新しいページ', exact: true }).first()).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
  await app.screenshot('workspace-empty-documents');

  await selectWorkspaceTab(screen, 'ソース');
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
  await expect(screen.getByRole('button', { name: 'ソースを追加', exact: true }).first()).toBeVisible();
  await app.screenshot('workspace-empty-sources');
  // The older per-kind tabs are gone; every item shares the Sources list.
  for (const label of ['記録', '資料', '参考資料', '画像']) {
    await expect(screen.getByRole('button', { name: label, exact: true })).not.toBeVisible();
  }
});

test('the workspace stays legible in dark appearance', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await device.setAppearance('dark');
  try {
    await createProject(screen);
    await expect(screen.getByText('チャットを始める', { exact: true })).toBeVisible();
    await selectWorkspaceTab(screen, '成果物');
    await expect(screen.getByText('資料はまだありません', { exact: true })).toBeVisible();
    await selectWorkspaceTab(screen, 'ソース');
    await expect(screen.getByRole('button', { name: 'ソースを追加', exact: true }).first()).toBeVisible();
    await expect(screen.getByRole('button', { name: '画像', exact: true })).not.toBeVisible();
    await app.screenshot('workspace-empty-sources-dark');
  } finally {
    await device.setAppearance('light');
  }
});

test('a source added in the workspace stays in the sources tab', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await createProject(screen);

  await selectWorkspaceTab(screen, 'ソース');
  await tapControl(screen.getByRole('button', { name: 'ソースを追加', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'テキスト・メモ', exact: true }));
  const title = 'E2E source ' + Date.now();
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill(title);
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await tapControl(screen, body);
  await body.pressSequentially('端末内にだけ保存する参考資料の本文です。');
  const closeKeyboard = screen.getByRole('button', { name: 'キーボードを閉じる', exact: true });
  if (await closeKeyboard.isVisible()) await tapControl(screen, closeKeyboard);
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByText(title).first()).toBeVisible({ timeout: 60_000 });

  await selectWorkspaceTab(screen, 'チャット');
  await selectWorkspaceTab(screen, 'ソース');
  await expect(screen.getByText(title).first()).toBeVisible();
  // A project-only source is not shown in the Library's ordinary list.
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByText(title, { exact: true })).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ファイルを検索', exact: true }));
  const query = screen.getByTestId('collection.search.input');
  await query.fill(title);
  await expect(screen.getByText(title).first()).toBeVisible();
});

test('the project list filters all, mine and shared', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'プロジェクト');

  await tapControl(screen.getByRole('button', { name: 'プロジェクトを検索', exact: true }));
  await expect(screen.getByTestId('collection.search.input')).toBeFocused();
  await tapControl(screen.getByTestId('collection.search.cancel'));

  const options = screen.getByLabel('プロジェクトの表示オプション');
  await tapControl(screen, options);
  await tapControl(screen, screen.getByRole('button', { name: '自分', exact: true }).last());
  await tapControl(screen, options);
  await tapControl(screen, screen.getByRole('button', { name: '共有', exact: true }).last());
  await expect(screen.getByText('共有されたプロジェクトはありません')).toBeVisible();
  await tapControl(screen, options);
  await tapControl(screen, screen.getByRole('button', { name: 'すべて', exact: true }).last());
  await expect(screen.getByRole('button', { name: 'プロジェクトを作成' }).first()).toBeVisible();
});

test('the sources tab offers recording and library items', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await createProject(screen);

  await selectWorkspaceTab(screen, 'ソース');
  await expect(screen.getByRole('button', { name: 'ソースを追加', exact: true }).first()).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: 'ソースを追加', exact: true }).first());
  for (const item of ['ライブラリから追加', '録音する', 'Web・YouTubeリンク', 'ファイル', '写真', 'テキスト・メモ']) {
    await expect(screen.getByRole('button', { name: item, exact: true })).toBeVisible();
  }
  await tapControl(screen.getByRole('button', { name: 'ライブラリから追加', exact: true }));
  await expect(screen.getByText('ライブラリから追加', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'キャンセル', exact: true }));
  await expect(screen.getByRole('button', { name: 'ソース', exact: true, selected: true })).toBeVisible();
});
