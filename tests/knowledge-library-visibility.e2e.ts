import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl, tapTab } from './ui-helpers';

// Library visibility is a display rule, not an access rule. A source captured
// inside a project stays out of the ordinary Library list, remains searchable,
// and returns to the Library when its project is deleted.
test('project-only sources stay out of the Library list, remain searchable and return on delete', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const project = 'Visibility-' + randomUUID().slice(0, 8);
  const title = 'Project only note ' + randomUUID().slice(0, 8);

  await tapTab(screen, 'プロジェクト');
  await tapControl(screen.getByRole('button', { name: 'プロジェクトを作成' }).first());
  await screen.getByPlaceholder('例：新規アプリ').fill(project);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await tapControl(screen.getByRole('button', { name: 'ソース', exact: true }));
  await tapControl(screen.getByRole('button', { name: 'ソースを追加', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'テキスト・メモ', exact: true }));
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill(title);
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await tapControl(screen, body);
  await body.pressSequentially('プロジェクト専用の本文です。');
  const closeKeyboard = screen.getByRole('button', { name: 'キーボードを閉じる', exact: true });
  if (await closeKeyboard.isVisible()) await tapControl(closeKeyboard);
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByText(title).first()).toBeVisible({ timeout: 60_000 });

  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByText(title, { exact: true })).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ファイルを検索', exact: true }));
  const query = screen.getByTestId('collection.search.input');
  await query.fill(title);
  await expect(screen.getByText(title).first()).toBeVisible();
  await tapControl(screen.getByTestId('collection.search.cancel'));

  await tapTab(screen, 'プロジェクト');
  await tapControl(screen.getByText(project, { exact: true }).first());
  await tapControl(screen.getByLabel('その他'));
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }).last());
  await expect(screen.getByText(project, { exact: true })).not.toBeVisible();

  // Deleting the project returns its project-only source to the Library.
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByText(title).first()).toBeVisible({ timeout: 30_000 });
  await app.screenshot('library-returned-project-source');
});

test('a Library page stays in the Library after it is added to a project', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const project = 'Library add ' + randomUUID().slice(0, 8);
  const page = 'Library page ' + randomUUID().slice(0, 8);

  await tapTab(screen, 'プロジェクト');
  await tapControl(screen.getByRole('button', { name: 'プロジェクトを作成' }).first());
  await screen.getByPlaceholder('例：新規アプリ').fill(project);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));

  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByLabel('表示と並べ替え'));
  await tapControl(screen.getByRole('button', { name: '新しいページ', exact: true }));
  await screen.getByPlaceholder('タイトル').fill(page);
  await screen.tapAt({ x: 215, y: 180 });
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());
  const row = screen.getByText(page, { exact: true }).first();
  await expect(row).toBeVisible();

  await row.longPress({ duration: 800 });
  await tapControl(screen.getByRole('button', { name: 'プロジェクトに追加', exact: true }));
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + project) }).first());
  await expect(row).toBeVisible();

  await tapTab(screen, 'プロジェクト');
  await tapControl(screen.getByText(project, { exact: true }).first());
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }));
  await expect(screen.getByText(page, { exact: true }).first()).toBeVisible();
  await app.screenshot('library-page-filed-still-in-library');
});
