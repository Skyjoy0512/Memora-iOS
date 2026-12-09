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
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
}

test('a page keeps its previous version and can restore it', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const stamp = Date.now();
  const title = `E2E履歴ページ ${stamp}`;

  await createProject(screen, `E2E History ${stamp}`);
  await tapControl(screen, screen.getByRole('button', { name: '成果物', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '新しいページ', exact: true }).first());
  await expect(screen.getByText('資料を編集', { exact: true })).toBeVisible();
  await screen.getByPlaceholder('タイトル').fill(title);
  const body = screen.getByRole('textbox', { name: 'ページの本文', exact: true });
  await body.fill('最初の版');
  await expect(screen.getByRole('button', { name: '完了', exact: true }).first()).toBeEnabled({ timeout: 20_000 });
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());

  await tapControl(screen, screen.getByRole('button', { name: new RegExp('^' + title + '、資料') }).first());
  await tapControl(screen, screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '編集', exact: true }));
  const editBody = screen.getByRole('textbox', { name: 'ページの本文', exact: true });
  await editBody.fill('二番目の版');
  await expect(screen.getByRole('button', { name: '完了', exact: true }).first()).toBeEnabled({ timeout: 20_000 });
  await tapControl(screen.getByRole('button', { name: '完了', exact: true }).first());

  await tapControl(screen, screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '変更履歴', exact: true }));
  const revision = screen.getByRole('button', { name: /最初の版/ }).first();
  await expect(revision).toBeVisible();
  await tapControl(screen, revision);
  await expect(screen.getByText('最初の版', { exact: true }).first()).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: 'この版に戻す', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '戻す', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await expect(screen.getByRole('button', { name: '最初の版', exact: true }).first()).toBeVisible();
  await app.screenshot('page-history-restored');
});
