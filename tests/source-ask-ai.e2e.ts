import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openFolderAddMenu, scrollToControl, selectFolderSection, tapControl, tapTab } from './ui-helpers';

// Uses the on-device model only. No provider key or network request is made.
// If the model cannot run, the app must say so instead of inventing an answer.
test('a saved note is answered from its text with an openable citation and survives restart', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const marker = 'SourceAsk-' + randomUUID().slice(0, 8);
  const title = '予算メモ ' + marker;
  const bodyText = 'この会議の予算は1200万円、担当は佐藤、期限は12月20日です。';

  async function closeKeyboard() {
    for (const label of ['キーボードを閉じる', '完了']) {
      const control = screen.getByRole('button', { name: label, exact: true }).first();
      if (await control.isVisible()) { await tapControl(control); break; }
    }
    await expect(screen.getByRole('keyboard')).not.toBeVisible();
  }

  async function pageDisclosure() {
    const bodyTab = screen.getByRole('button', { name: '本文', exact: true }).first();
    await expect(bodyTab).toBeVisible({ timeout: 15_000 });
    await tapControl(bodyTab);
  }

  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノートを書く', exact: true }));
  const titleField = screen.getByRole('textbox', { name: 'タイトル', exact: true });
  await tapControl(screen, titleField).catch(() => {});
  await titleField.fill(title);
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await scrollToControl(screen, body);
  await tapControl(screen, body);
  await expect(body).toBeFocused();
  await body.pressSequentially(bodyText);
  await closeKeyboard();
  await scrollToControl(screen, screen.getByRole('button', { name: '保存', exact: true }));
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first()).toBeVisible({ timeout: 60_000 });
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first());
  await pageDisclosure();
  await expect(screen.getByText(bodyText, { exact: true })).toBeVisible({ timeout: 60_000 });
  let sheetOpen = false;
  for (let attempt = 0; attempt < 3 && !sheetOpen; attempt++) {
    await tapControl(screen.getByTestId('source.askAI'));
    try {
      await expect(screen.getByTestId('ai.composer.input')).toBeVisible({ timeout: 3_000 });
      sheetOpen = true;
    } catch {}
  }
  expect(sheetOpen).toBe(true);
  const composer = screen.getByTestId('ai.composer.input');
  await tapControl(screen, composer);
  await expect(composer).toBeFocused();
  await composer.pressSequentially('予算はいくらですか？');
  await expect(composer).toHaveValue('予算はいくらですか？');
  await tapControl(screen.getByTestId('ai.composer.send'));
  // On-device generation can take a while; the answer must be grounded in the
  // note, not a generic reply.
  await expect(screen.getByText(/1,?200/).first()).toBeVisible({ timeout: 120_000 });
  const citation = screen.getByRole('button', { name: new RegExp('^' + title) }).last();
  await expect(citation).toBeVisible({ timeout: 30_000 });
  await app.screenshot('source-ask-ai-answer');
  await tapControl(citation);
  await pageDisclosure();
  await expect(screen.getByText(bodyText, { exact: true })).toBeVisible({ timeout: 30_000 });
  await app.screenshot('source-ask-ai-citation');
  await app.restart();
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first());
  await selectFolderSection(screen, 'ファイル');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + title + '、') }).first());
  await pageDisclosure();
  await expect(screen.getByText(bodyText, { exact: true })).toBeVisible({ timeout: 60_000 });
  await app.screenshot('source-ask-ai-restored');
});
