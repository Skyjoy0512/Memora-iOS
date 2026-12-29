import { randomUUID } from 'node:crypto';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, selectFolderSection, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql } from './sqlite-fixture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

test('video transcript retry keeps the connected YouTube account', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'YT-' + randomUUID().slice(0, 8);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await tapControl(screen, screen.getByPlaceholder('フォルダ名')).catch(() => {});
  await screen.getByPlaceholder('フォルダ名').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();

  const identity = await device.foregroundApp();
  const bundleId = identity.bundleId!;
  const database = isolatedDatabase(marker, bundleId, 'memoraSpaces');
  const spaces = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
  const folder = spaces.find((space: any) => space.name === marker);
  if (!folder) throw new Error('YouTube fixture folder was not saved');
  await device.closeApp();

  const date = Date.now() / 1000 - 978307200;
  const source = {
    id: randomUUID(), projectID: folder.id, kind: 'youtube', title: '字幕確認動画',
    originalURL: 'https://www.youtube.com/watch?v=abcdefghijk',
    createdAt: date, updatedAt: date, processingStatus: 'unavailable',
    privacy: {
      classification: 'unknown', allowsCloudAI: false, allowsAutomaticAgentAccess: false,
      allowsAutomaticWebhook: false, allowsTeamSharing: false, updatedAt: date,
    },
  };
  const bytes = Buffer.from(JSON.stringify([source]), 'utf8').toString('hex');
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraProjectSources.v2',X'${bytes}',${date});`);

  await device.openApp(bundleId, { relaunch: true, launchArguments: ['-MEMORA_UI_PREVIEW', 'youtube-connected'] });
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + marker + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  const row = screen.getByRole('button', { name: /^字幕確認動画、/ }).first();
  await expect(row).toBeVisible();
  await tapControl(row);
  const addTranscript = screen.getByRole('button', { name: '動画・字幕ファイルを追加', exact: true });
  await expect(addTranscript).toBeVisible();
  await tapControl(addTranscript);
  await expect(screen.getByText('字幕・動画を追加', { exact: true }).first()).toBeVisible();

  const youtubeGroup = screen.getByLabel('所有する動画の字幕を取得', { exact: true }).first();
  await expect(youtubeGroup).toBeVisible();
  await tapControl(youtubeGroup);
  const retry = screen.getByRole('button', { name: '字幕を再取得', exact: true });
  const disconnect = screen.getByRole('button', { name: 'YouTubeの接続を解除', exact: true });
  await expect(retry).toBeVisible();
  await expect(disconnect).toBeVisible();
  await tapControl(retry);

  await expect(screen.getByText('YouTubeの字幕を自動取得する接続がありません。お持ちの動画・字幕ファイルを追加できます。', { exact: true }))
    .toBeVisible({ timeout: 15_000 });
  await expect(retry).toBeVisible();
  await expect(disconnect).toBeVisible();
  await expect(screen.getByRole('button', { name: 'YouTubeに接続', exact: true })).not.toBeVisible();
});
