import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql } from './sqlite-fixture-helpers';
import { randomUUID } from 'node:crypto';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

async function openCollection(screen: any, name: string) {
  await tapControl(screen, screen.getByLabel('メニュー').first());
  // The sidebar appends a count once a collection has saved records.
  await tapControl(screen, screen.getByRole('button', { name: new RegExp(`^${name}(?:、|$)`) }));
}

async function openSavedDocument(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  // Seed one written document into the isolated store, then restart.
  const marker = 'saved-document-' + randomUUID();
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByText(marker, { exact: true }).first()).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId, 'memoraSpaces');
  const createdAt = Date.now() / 1000 - 978307200;
  const documents = JSON.stringify([{
    id: randomUUID(), title: 'Research review', kind: 'document',
    markdown: 'Research direction discussed.', slides: [], createdAt, updatedAt: createdAt,
  }]);
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraDocuments',X'${Buffer.from(documents).toString('hex')}',${createdAt});`);
  await app.restart();
  await tapTab(screen, 'ライブラリ');
  const back = screen.getByTestId('BackButton').first();
  if (await back.isVisible()) await tapControl(back);
  await openCollection(screen, '成果物');
  await tapControl(screen, screen.getByRole('button', { name: /^Research review、/ }));
  await expect(screen.getByText(/Research direction discussed/).first()).toBeVisible();
}

test('collection polish: people search keeps notes, detail navigation and cancellation', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openCollection(screen, '人物');
  await tapControl(screen, screen.getByRole('button', { name: '人を追加', exact: true }));
  const addField = screen.getByRole('textbox', { name: '名前で検索、または入れる' });
  await tapControl(screen, addField).catch(() => {});
  await addField.fill('Mori');
  await tapControl(screen, screen.getByRole('button', { name: 'Moriを追加', exact: true }));
  await tapControl(screen, addField).catch(() => {});
  await addField.fill('Sato');
  await tapControl(screen, screen.getByRole('button', { name: 'Satoを追加', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '完了', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: /^Mori、/ }));
  await tapControl(screen, screen.getByLabel('その他'));
  await tapControl(screen, screen.getByRole('button', { name: '編集', exact: true }));
  const memo = screen.getByPlaceholder('メモ');
  await expect(memo).toBeVisible();
  await tapControl(screen, memo);
  await tapControl(screen, memo).catch(() => {});
  await memo.fill('Design team');
  await tapControl(screen, screen.getByRole('button', { name: '保存', exact: true }));
  await expect(screen.getByPlaceholder('メモ')).not.toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '戻る', exact: true }).first());
  await tapControl(screen, screen.getByLabel('人物を検索'));
  await expect(screen.getByText(/名前やメモ/).first()).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).not.toBeVisible();
  await expect(screen.getByRole('button', { name: /^Mori、/ })).not.toBeVisible();
  const query = screen.getByPlaceholder('名前・メモを検索');
  await expect(query).toBeVisible();
  await tapControl(query);
  await tapControl(screen, query).catch(() => {});
  await query.fill('mori design');
  const mori = screen.getByRole('button', { name: /^Mori、/ });
  await expect(mori).toBeVisible();
  await expect(screen.getByRole('button', { name: /^Sato、/ })).not.toBeVisible();
  await app.screenshot('people-search-light');
  await tapControl(screen, mori);
  await expect(screen.getByText('Design team', { exact: true }).last()).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '戻る', exact: true }).first());
  await expect(query).toHaveValue('mori design');
  await expect(screen.getByTestId('ai.composer.input')).not.toBeVisible();
  await tapControl(screen, screen.getByLabel('検索語を消去'));
  await tapControl(screen, query);
  await tapControl(screen, query).catch(() => {});
  await query.fill('zz-no-person');
  await device.setAppearance('dark');
  await expect(screen.getByText(/見つかりません/).first()).toBeVisible();
  await app.screenshot('people-search-empty-dark');
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
  await expect(screen.getByRole('button', { name: /^Mori、/ })).toBeVisible();
  await expect(screen.getByRole('button', { name: /^Sato、/ })).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).toBeVisible();
});

test('collection polish: documents menu keeps existing actions and search empty state', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openCollection(screen, '成果物');
  await expect(screen.getByText('成果物はまだありません')).toBeVisible();
  await app.screenshot('documents-empty-light');
  await tapControl(screen, screen.getByLabel('新しく作る'));
  for (const name of ['メール下書き', '会社テンプレート']) {
    await expect(screen.getByRole('button', { name, exact: true })).toBeVisible();
  }
  await expect(screen.getByRole('button', { name: /週報/ })).toHaveCount(0);
  await screen.tapAt({ x: 200, y: 700 });
  await tapControl(screen, screen.getByLabel('成果物を検索').first());
  await expect(screen.getByText(/タイトル・本文/).first()).toBeVisible();
  await expect(screen.getByTestId('ai.composer.input')).not.toBeVisible();
  await tapControl(screen, screen.getByPlaceholder('タイトル・本文を検索')).catch(() => {});
  await screen.getByPlaceholder('タイトル・本文を検索').fill('missing');
  await expect(screen.getByText(/見つかりません/).first()).toBeVisible();
  await app.screenshot('documents-search-empty');
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
  await expect(screen.getByLabel('新しく作る')).toBeVisible();
});

test('collection polish: compact document menu opens mail drafts and company templates', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openCollection(screen, '成果物');
  await tapControl(screen, screen.getByLabel('新しく作る'));
  await tapControl(screen, screen.getByRole('button', { name: 'メール下書き', exact: true }));
  await expect(screen.getByText('下書きはありません', { exact: true })).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '戻る', exact: true }).first());
  await tapControl(screen, screen.getByLabel('新しく作る'));
  await tapControl(screen, screen.getByRole('button', { name: '会社テンプレート', exact: true }));
  await expect(screen.getByRole('button', { name: 'DOCX・PPTXを登録', exact: true })).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '戻る', exact: true }).first());
  await expect(screen.getByLabel('新しく作る')).toBeVisible();
});

test('collection polish: document edits confirm discard, save and restore after restart', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await openSavedDocument(app, device, screen);
  await tapControl(screen, screen.getByLabel('その他'));
  await tapControl(screen, screen.getByRole('button', { name: '編集', exact: true }));
  await expect(screen.getByRole('button', { name: '保存', exact: true })).toBeDisabled();
  const originalBody = await screen.getByLabel('成果物の本文').inputValue();
  const titleField = screen.getByPlaceholder('タイトル');
  await tapControl(screen, titleField);
  await tapControl(screen, titleField).catch(() => {});
  await titleField.fill('Research brief');
  await expect(screen.getByRole('button', { name: '保存', exact: true })).toBeEnabled();
  await tapControl(screen, screen.getByRole('button', { name: '完了', exact: true }));
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
  // The system draws the destructive action only; tapping outside keeps editing.
  await expect(screen.getByText('変更を破棄しますか？', { exact: true })).toBeVisible();
  await app.screenshot('document-discard-confirmation');
  await screen.tapAt({ x: 200, y: 160 });
  await expect(screen.getByText('変更を破棄しますか？', { exact: true })).not.toBeVisible();
  await expect(screen.getByPlaceholder('タイトル')).toHaveValue('Research brief');
  await expect(screen.getByLabel('成果物の本文')).toHaveValue(originalBody);
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: '変更を破棄', exact: true }));
  await tapControl(screen, screen.getByLabel('その他'));
  await tapControl(screen, screen.getByRole('button', { name: '編集', exact: true }));
  await expect(screen.getByPlaceholder('タイトル')).not.toHaveValue('Research brief');
  const retryTitle = screen.getByPlaceholder('タイトル');
  await tapControl(screen, retryTitle);
  await tapControl(screen, retryTitle).catch(() => {});
  await retryTitle.fill('Research brief');
  await tapControl(screen, screen.getByRole('button', { name: '保存', exact: true }));
  await app.restart();
  await openCollection(screen, '成果物');
  await tapControl(screen, screen.getByLabel('成果物を検索').first());
  const query = screen.getByPlaceholder('タイトル・本文を検索');
  await tapControl(screen, query);
  await tapControl(screen, query).catch(() => {});
  await query.fill('brief direction');
  const result = screen.getByRole('button', { name: /^Research brief、/ });
  await expect(result).toBeVisible();
  await app.screenshot('documents-search-result');
  await tapControl(screen, result);
  await tapControl(screen, screen.getByLabel('その他'));
  await tapControl(screen, screen.getByRole('button', { name: '編集', exact: true }));
  await expect(screen.getByLabel('成果物の本文')).toHaveValue(originalBody);
  await tapControl(screen, screen.getByRole('button', { name: 'やめる', exact: true }));
});
