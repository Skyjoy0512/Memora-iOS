import { randomUUID } from 'node:crypto';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openFolderAddMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql } from './sqlite-fixture-helpers';

// Only the dedicated scenario's UI-created source is seeded as interrupted.
// Reopening must reconcile its status, never automatically fetch its URL.
test('interrupted source status recovers on launch without fetching content', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const marker = 'source-interrupted-' + randomUUID();
  const project = 'Interrupted-' + randomUUID().slice(0, 8);
  const url = 'https://example.com/' + marker;

  async function createFolder() {
    await tapTab(screen, 'ライブラリ');
    await tapControl(screen.getByTestId('library.options'));
    await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
    await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
    await screen.getByPlaceholder('フォルダ名').fill(project);
    await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
    await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
    await selectFolderSection(screen, 'ファイル');
  }

  await createFolder();
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ノートを書く', exact: true }));
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await tapControl(screen, body);
  await expect(body).toBeFocused();
  await body.pressSequentially(url);
  for (const label of ['キーボードを閉じる', '完了']) {
    const control = screen.getByRole('button', { name: label, exact: true }).first();
    if (await control.isVisible()) { await tapControl(control); break; }
  }
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByRole('button', { name: /^example\.com/ }).first()).toBeVisible({ timeout: 60_000 });
  const identity = await device.foregroundApp();
  if (identity.bundleId !== 'app.bitrig.new.811eee03-bad9-4f5e-9d1d-d2820c1e93b4') throw new Error('Unexpected app');
  const database = isolatedDatabase(marker, identity.bundleId, 'memoraProjectSources.v2');
  const read = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraProjectSources.v2';"));
  const sources = read();
  const matches = sources.filter((source: any) => source.originalURL === url);
  expect(matches).toHaveLength(1);
  const original = { ...matches[0] };
  expect(original.kind).toBe('web');
  matches[0].processingStatus = 'processing';
  const bytes = Buffer.from(JSON.stringify(sources), 'utf8').toString('hex');
  sql(database, `UPDATE documents SET data=X'${bytes}' WHERE key='memoraProjectSources.v2' AND instr(CAST(data AS TEXT), '${marker}')>0;`);
  expect(read().find((source: any) => source.id === original.id).processingStatus).toBe('processing');

  await app.restart();
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + project + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await tapControl(screen.getByRole('button', { name: /^example\.com/ }).first());
  const notice = '処理が途中で止まりました。資料は残っています。自動では再開しません。必要なら、もう一度お試しください。';
  await expect(screen.getByText(notice, { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'もう一度試す', exact: true })).toBeEnabled();
  const recovered = { ...read().find((source: any) => source.id === original.id) };
  expect(recovered.processingStatus).toBe('failed');
  expect(recovered.errorInformation).toBe(notice);
  delete recovered.errorInformation;
  delete recovered.processingStatus;
  const retained = { ...original };
  delete retained.errorInformation;
  delete retained.processingStatus;
  expect(recovered).toEqual(retained);
  expect(recovered.extractedTextReference).toBeUndefined();
  await app.screenshot('source-interruption-recovered-without-fetch');
  await app.restart();
  expect(read().find((source: any) => source.id === original.id)).toEqual({ ...retained, processingStatus: 'failed', errorInformation: notice });
});
