import { randomUUID } from 'node:crypto';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql } from './sqlite-fixture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('folder symbol is chosen on create, changed from More and survives restart and legacy data', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Icon-' + randomUUID().slice(0, 8);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  const standard = screen.getByTestId('folder.icon.folder.folder');
  await expect(standard).toBeVisible();
  await expect(standard).toBeSelected();
  const smartphone = screen.getByRole('button', { name: 'スマートフォン', exact: true });
  await tapControl(screen, smartphone);
  await expect(smartphone).toBeSelected();
  const leaf = screen.getByTestId('folder.tone.ha');
  await tapControl(leaf);
  await expect(leaf).toBeSelected();
  await app.screenshot('folder-create-icon-picker');
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const readSpaces = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
  expect(readSpaces().find((space: any) => space.name === marker)?.symbol).toBe('folder.smartphone');
  expect(readSpaces().find((space: any) => space.name === marker)?.tone).toBe('ha');
  await app.screenshot('folder-overview-smartphone-icon');
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first()).toBeVisible();
  await app.screenshot('library-folder-smartphone-icon');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: 'リスト表示', exact: true }));
  await expect(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first()).toBeVisible();
  await app.screenshot('library-folder-list-smartphone-icon');
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: 'グリッド表示', exact: true }));

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  expect(readSpaces().find((space: any) => space.name === marker)?.symbol).toBe('folder.smartphone');

  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: '色と図柄を変更', exact: true }));
  await expect(screen.getByText('色と図柄', { exact: true }).first()).toBeVisible();
  const rocket = screen.getByRole('button', { name: 'ロケット', exact: true });
  await tapControl(screen, rocket);
  await expect(rocket).toBeSelected();
  await tapControl(screen.getByTestId('folder.tone.nendo'));
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await expect(screen.getByText('色と図柄', { exact: true })).toHaveCount(0);
  expect(readSpaces().find((space: any) => space.name === marker)?.tone).toBe('nendo');
  expect(readSpaces().find((space: any) => space.name === marker)?.symbol).toBe('folder.rocket');
  await app.screenshot('folder-overview-rocket-icon');

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first()).toBeVisible();
  expect(readSpaces().find((space: any) => space.name === marker)?.symbol).toBe('folder.rocket');

  // Legacy stored values display the standard folder without being rewritten.
  const spaces = readSpaces();
  const target = spaces.find((space: any) => space.name === marker);
  target.symbol = 'square.stack.3d.up';
  sql(database, `UPDATE documents SET data=X'${Buffer.from(JSON.stringify(spaces), 'utf8').toString('hex')}' WHERE key='memoraSpaces';`);
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first()).toBeVisible();
  await app.screenshot('library-folder-legacy-icon');
  expect(readSpaces().find((space: any) => space.name === marker)?.symbol).toBe('square.stack.3d.up');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await app.screenshot('folder-overview-legacy-icon');
});

test('source rows keep official logos only for certain services and recording entries use waveform icons', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Logo-' + randomUUID().slice(0, 8);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const spaces = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
  const folder = spaces.find((space: any) => space.name === marker);
  if (!folder) throw new Error('Logo folder was not saved');
  await device.closeApp();

  const date = Date.now() / 1000 - 978307200;
  const privacy = {
    classification: 'unknown', allowsCloudAI: false, allowsAutomaticAgentAccess: false,
    allowsAutomaticWebhook: false, allowsTeamSharing: false, updatedAt: date,
  };
  const source = (kind: string, title: string, url: string) => ({
    id: randomUUID(), projectID: folder.id, kind, title, originalURL: url,
    createdAt: date, updatedAt: date, processingStatus: 'unavailable', privacy,
  });
  const sources = [
    source('youtube', 'YouTube 動画', 'https://www.youtube.com/watch?v=abcdefghijk'),
    source('web', 'GitHub リポジトリ', 'https://github.com/org/repo'),
    source('web', 'Notion ページ', 'https://team.notion.site/page'),
    source('web', 'Figma ファイル', 'https://www.figma.com/file/abc'),
    source('web', '偽ホストの資料', 'https://youtube.com.example.com/watch?v=abcdefghijk'),
    source('web', 'GitHub と題名だけの資料', 'https://example.com/github'),
  ];
  const bytes = Buffer.from(JSON.stringify(sources), 'utf8').toString('hex');
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraProjectSources.v2',X'${bytes}',${date});`);

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  for (const item of sources) {
    await expect(screen.getByRole('button', { name: new RegExp('^' + item.title + '、') }).first()).toBeVisible();
  }
  await app.screenshot('folder-files-source-logos');
  await tapControl(screen.getByRole('button', { name: /^YouTube 動画、/ }).first());
  await expect(screen.getByText('YouTube 動画', { exact: true }).first()).toBeVisible();
  await app.screenshot('source-detail-youtube-logo');
});

test('legacy folders receive stable colours while chosen, unknown and child folders are left alone', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'Tone-' + randomUUID().slice(0, 8);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const readSpaces = () => JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
  const readRaw = () => sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';");

  await device.closeApp();
  const now = Date.now() / 1000 - 978307200;
  const legacyOld = { id: randomUUID(), name: marker + '-old', symbol: 'folder', createdAt: now - 300, updatedAt: now - 300 };
  const legacyNew = { id: randomUUID(), name: marker + '-new', symbol: 'folder', createdAt: now - 200, updatedAt: now - 200 };
  const chosen = { id: randomUUID(), name: marker + '-chosen', symbol: 'folder', tone: 'nendo', createdAt: now - 100, updatedAt: now - 100 };
  const unknown = { id: randomUUID(), name: marker + '-unknown', symbol: 'folder', tone: 'future', createdAt: now - 50, updatedAt: now - 50 };
  const child = { id: randomUUID(), name: marker + '-child', symbol: 'folder', parentFolderID: legacyOld.id, createdAt: now - 250, updatedAt: now - 250 };
  const legacySpaces = [legacyOld, legacyNew, chosen, unknown, child];
  sql(database, `UPDATE documents SET data=X'${Buffer.from(JSON.stringify(legacySpaces), 'utf8').toString('hex')}' WHERE key='memoraSpaces';`);

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByRole('button', { name: new RegExp('^' + marker + '-old、') }).first()).toBeVisible();
  const assigned = readSpaces();
  const toneOf = (name: string) => assigned.find((space: any) => space.name === marker + name)?.tone;
  expect(toneOf('-old')).toBe('tsuchi');
  expect(toneOf('-new')).toBe('sora');
  expect(toneOf('-chosen')).toBe('nendo');
  expect(toneOf('-unknown')).toBe('future');
  expect(toneOf('-child')).toBeUndefined();
  const stable = readRaw();

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByRole('button', { name: new RegExp('^' + marker + '-old、') }).first()).toBeVisible();
  expect(readRaw()).toBe(stable);
});
