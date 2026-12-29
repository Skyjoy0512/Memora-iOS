import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { focusComposer, launchMemora, openFolderAddMenu, openSettingsGallery, replaceEditorWithPaste, requireRootMenu, tapControl as tap, tapTab as tab } from './ui-helpers';

const settle = (ms = 450) => new Promise<void>(resolve => setTimeout(resolve, ms));

async function typeFocused(input: any, text: string) {
  // focus is already in the field; single-character presses keep the caret.
  for (const character of Array.from(text)) await input.press(character);
}

async function openLink(app: any, device: any, screen: any, url: string) {
  await device.openLink(url);
  const confirmation = screen.getByRole('button', { name: '開く', exact: true });
  try {
    await expect(confirmation).toBeVisible({ timeout: 4_000 });
    await tap(screen, confirmation);
  } catch { /* Some routes open without a confirmation sheet. */ }
  await new Promise<void>(resolve => { setTimeout(resolve, 600); });
  const menu = screen.getByLabel('メニュー').first();
  if (!await menu.isVisible().catch(() => false)) {
    await app.restart();
    await requireRootMenu(app, screen);
    const tabName = url.includes('journal') ? 'ジャーナル' : url.includes('ask-ai') ? 'Ask AI' : 'ライブラリ';
    await tab(screen, tabName);
  }
}

async function fillComposer(screen: any, text: string) {
  const input = await focusComposer(screen);
  // The focused native field expands. Resolve its new frame before filling.
  await tap(screen, input).catch(() => {});
  await input.fill(text);
  return input;
}

async function scrollTo(screen: any, locator: any) {
  for (let i = 0; i < 9; i++) {
    if (await locator.isVisible()) return;
    await screen.swipe({ from: { x: 215, y: 700 }, to: { x: 215, y: 300 }, duration: 500 });
  }
  throw new Error('target not reached');
}

async function review(app: any, screen: any, device: any) {
  await openLink(app, device, screen, 'memora://projects');
  await tap(screen, screen.getByLabel('メニュー'));
  await tap(screen, screen.getByRole('button', { name: '設定', exact: true }).last());
  await expect(screen.getByText('録音').first()).toBeVisible();
  await openSettingsGallery(screen);
  await tap(screen, screen.getByText('デザインと保存の検証'));
  await expect(screen.getByText('予定の表示例・保存しません', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('BackButton')).toHaveCount(1);
}

afterEach(async ({ device }) => {
  await device.setAppearance('light');
});

test('design: navigation and settings in light and dark', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await openLink(app, device, screen, 'memora://projects');
    await expect(screen.getByTestId('library.options')).toBeVisible();
    await app.screenshot(`library-${appearance}`);
    await openLink(app, device, screen, 'memora://journal');
    await expect(screen.getByTestId('root.tab.journal')).toBeSelected();
    await expect(screen.getByText('1日が、1本の線になります', { exact: true })).toBeVisible();
    await tab(screen, 'Ask AI');
    await expect(screen.getByLabel('新しいチャット')).toHaveCount(0);
    await app.screenshot(`ask-${appearance}`);
    await tap(screen, screen.getByLabel('メニュー').first());
    await tap(screen, screen.getByTestId('sidebar.settings'));
    await expect(screen.getByText('録音').first()).toBeVisible();
    await app.screenshot(`settings-${appearance}`);
  }
  await device.setAppearance('light');
});

test('design: mentions search, select twice, preserve focus, remove and use plus', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openLink(app, device, screen, 'memora://ask-ai');
  const input = screen.getByTestId('ai.composer.input');
  await fillComposer(screen, '@file');
  const files = screen.getByRole('button', { name: 'ファイル・記録の検索、利用可能', exact: true });
  await expect(files).toBeVisible();
  await app.screenshot('mention-filtered');
  await tap(screen, files);
  await expect(input).toHaveValue(/\[@ファイル・記録の検索\]/);
  // The cursor moves after the token renders; let the native selection settle.
  await settle();
  await expect(screen.getByRole('keyboard')).toBeVisible();
  await typeFocused(input, '@brief');
  await tap(screen, screen.getByRole('button', { name: 'フォルダの要点整理、利用可能', exact: true }));
  await expect(screen.getByLabel('フォルダの要点整理の指定を削除')).toBeVisible();
  await settle();
  await expect(screen.getByLabel('ファイル・記録の検索の指定を削除')).toBeVisible();
  await expect(screen.getByRole('keyboard')).toBeVisible();
  await tap(screen, screen.getByLabel('ファイル・記録の検索の指定を削除'));
  await expect(input).not.toHaveValue(/ファイル・記録の検索/);
  await tap(screen, screen.getByTestId('ai.composer.add'));
  await expect(screen.getByRole('switch', { name: 'Webで検索', exact: true })).toBeVisible();
  await screen.swipe({ from: { x: 200, y: 180 }, to: { x: 200, y: 760 }, duration: 500 });
  await expect(screen.getByRole('keyboard')).toBeVisible();
  await tap(screen, input).catch(() => {});
  await input.fill('');
});

test('design: unavailable integrations explain their state', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openLink(app, device, screen, 'memora://ask-ai');
  const input = screen.getByTestId('ai.composer.input');
  await fillComposer(screen, '@Drive');
  await expect(screen.getByRole('button', { name: 'Google Drive、利用不可', exact: true })).toBeVisible();
  await tap(screen, screen.getByRole('button', { name: 'Google Drive、利用不可', exact: true }));
  await expect(screen.getByText(/未接続|未対応|利用できません|準備中/).first()).toBeVisible();
});

test('design: project mentions preserve scope and the folder three tabs', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openLink(app, device, screen, 'memora://projects');
  await tap(screen, screen.getByTestId('library.options'));
  await tap(screen, screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tap(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(`E2E Scope ${Date.now()}`);
  await tap(screen, screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true }).first()).toBeVisible();
  for (const name of ['概要', 'ファイル', 'チャット', '成果物']) {
    await tap(screen, screen.getByRole('button', { name, exact: true }).first());
    await expect(screen.getByRole('button', { name, exact: true, selected: true })).toBeVisible();
  }
  const input = screen.getByTestId('ai.composer.input');
  await openFolderAddMenu(screen);
  await tap(screen, screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true }));
  await expect(screen.getByText('ノートと資料', { exact: true }).first()).toBeVisible();
  await tap(screen, screen.getByRole('button', { name: 'ノートを書く', exact: true }));
  await tap(screen, screen.getByRole('textbox', { name: 'タイトル', exact: true })).catch(() => {});
  await screen.getByRole('textbox', { name: 'タイトル', exact: true }).fill('ScopeEvidence');
  const body = screen.getByRole('textbox', { name: 'ノート本文', exact: true });
  await tap(screen, body);
  await expect(body).toBeFocused();
  await body.pressSequentially('Offline source for scoped mention verification.');
  await screen.tapAt({ x: 220, y: 450 });
  await expect(screen.getByRole('keyboard')).not.toBeVisible();
  await tap(screen, screen.getByTestId('source.add'));
  await expect(body).not.toBeVisible({ timeout: 30_000 });
  await fillComposer(screen, '@ScopeEvidence');
  await tap(screen, screen.getByRole('button', { name: 'ScopeEvidence、利用可能', exact: true }));
  await expect(screen.getByLabel('ScopeEvidenceの指定を削除')).toBeVisible();
  await app.screenshot('project-source-mention');
  await tap(screen, input).catch(() => {});
  await input.fill('');
  await fillComposer(screen, '@brief');
  await tap(screen, screen.getByRole('button', { name: 'フォルダの要点整理、利用可能', exact: true }));
  await expect(screen.getByLabel('フォルダの要点整理の指定を削除')).toBeVisible();
  await settle();
  await typeFocused(input, '@Notion');
  await expect(screen.getByRole('button', { name: 'Notion、利用不可', exact: true })).toBeVisible();
  await tap(screen, input).catch(() => {});
  await input.fill('@ScopeEvidence');
  await tap(screen, screen.getByRole('button', { name: 'ScopeEvidence、利用可能', exact: true }));
  await openLink(app, device, screen, 'memora://ask-ai');
  await expect(screen.getByLabel('ScopeEvidence、利用不可、情報を表示')).toBeVisible();
  await tap(screen, screen.getByTestId('ai.composer.send'));
  await expect(screen.getByText(/この資料は所属フォルダ内のAsk AI/)).toBeVisible();
  await tap(screen, screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await expect(input).toHaveValue(/ScopeEvidence/);
  await tap(screen, input).catch(() => {});
  await input.fill('');
});

test('design: long Markdown edits use real SQLite persistence across restart', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await review(app, screen, device);
  await scrollTo(screen, screen.getByText('検証データを片付ける'));
  await tap(screen, screen.getByText('検証データを片付ける'));
  await scrollTo(screen, screen.getByText('検証用の要約を作成'));
  await tap(screen, screen.getByText('検証用の要約を作成'));
  await tap(screen, screen.getByText('検証用の要約を開く'));
  const heading = screen.getByRole('button', { name: '担当と期限は、記録で確認できた内容だけを記載します。', exact: true });
  await scrollTo(screen, heading);
  await expect(heading).toBeVisible();
  await app.screenshot('summary-long-light');
  await device.setAppearance('dark');
  await app.screenshot('summary-long-dark');
  await tap(screen, heading);
  await expect(screen.getByRole('keyboard')).toBeVisible();
  const summaryEditor = screen.getByRole('textbox');
  await expect(summaryEditor).toBeFocused();
  await replaceEditorWithPaste(screen, device, summaryEditor, 'E2E保存確認');
  await tap(screen, screen.getByRole('button', { name: '完了', exact: true }));
  await expect(screen.getByRole('button', { name: 'E2E保存確認', exact: true })).toBeVisible();
  await app.restart();
  await review(app, screen, device);
  await scrollTo(screen, screen.getByText('SQLiteの保存を確認'));
  await tap(screen, screen.getByText('SQLiteの保存を確認'));
  await expect(screen.getByText('SQLite再読込一致：編集内容を保存済み')).toBeVisible();
  await tap(screen, screen.getByText('検証用の要約を開く'));
  await expect(screen.getByRole('button', { name: 'E2E保存確認', exact: true })).toBeVisible();
  await device.setAppearance('light');
});

test('design: conversation typography renders Japanese prose in both appearances', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await review(app, screen, device);
  await tap(screen, screen.getByTestId('BackButton').last());
  await tap(screen, screen.getByText('OSSの部分移植（表示比較）'));
  await expect(screen.getByText('今週の方針', { exact: true })).toBeVisible();
  await expect(screen.getByText('読者が判断できる順番で、提案の構成と未確認事項を整理します。')).toBeVisible();
  await app.screenshot('conversation-fixture-light');
  await device.setAppearance('dark');
  await app.screenshot('conversation-fixture-dark');
  await device.setAppearance('light');
});
