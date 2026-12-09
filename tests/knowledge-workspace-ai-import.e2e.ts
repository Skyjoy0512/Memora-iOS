import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { execFileSync } from 'node:child_process';
import { realpathSync } from 'node:fs';
import { join } from 'node:path';
import { launchMemora, selectLibrarySection, tapControl, tapTab } from './ui-helpers';

const bundleID = 'app.bitrig.new.811eee03-bad9-4f5e-9d1d-d2820c1e93b4';

/// The app container of the dedicated test simulator, never Bitrig's preview.
function appDatabase() {
  const udid = process.env.MEMORA_E2E_SIMULATOR;
  if (!udid) throw new Error('MEMORA_E2E_SIMULATOR is required');
  const args = ['simctl'];
  const deviceSet = process.env.AGENT_DEVICE_IOS_SIMULATOR_DEVICE_SET;
  if (deviceSet) args.push('--set', deviceSet);
  args.push('get_app_container', udid, bundleID, 'data');
  const container = realpathSync(execFileSync('xcrun', args,
    { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim());
  return join(container, 'Library', 'Application Support', 'Memora', 'memora.sqlite');
}

function sql(database: string, statement: string) {
  execFileSync('/usr/bin/sqlite3', ['-cmd', '.timeout 5000', database, statement],
    { encoding: 'utf8', timeout: 10_000, stdio: ['ignore', 'pipe', 'pipe'] });
}

async function createProject(screen: any) {
  await tapTab(screen, 'ライブラリ');
  const back = screen.getByTestId('BackButton');
  if (await back.isVisible()) await tapControl(screen, back);
  await selectLibrarySection(screen, 'プロジェクト');
  await tapControl(screen, screen.getByRole('button', { name: 'プロジェクトを作成' }).first());
  await screen.getByPlaceholder('例：新規アプリ').fill('E2E 履歴の取り込み');
  await tapControl(screen, screen.getByRole('button', { name: '作成' }));
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
}

test('an existing Ask AI exchange can be added to a workspace chat', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await device.closeApp();

  const database = appDatabase();
  const question = `E2E履歴の質問 ${Date.now()}`;
  const answer = 'E2E履歴の回答です。資料から確認した内容をここに残します。';
  const entry = [{
    id: 'A1B2C3D4-E5F6-4A7B-8C9D-0E1F2A3B4C5D',
    question,
    answer,
    scopeLabel: 'ライブラリ',
    createdAt: 818154000,
    engineLabel: 'E2Eエンジン',
    modelLabel: 'E2Eモデル',
  }];
  const hex = Buffer.from(JSON.stringify(entry), 'utf8').toString('hex');
  sql(database, `INSERT OR REPLACE INTO documents (key,data,updated_at) VALUES ('memoraAIHistory', X'${hex}', 0);`);
  await app.restart();

  await createProject(screen);
  await tapControl(screen, screen.getByRole('button', { name: 'チャット', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen, screen.getByRole('button', { name: 'Ask AIの履歴から追加', exact: true }));
  await expect(screen.getByText(question).first()).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: new RegExp(question) }).first());

  await expect(screen.getByText(question, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText(answer, { exact: true }).first()).toBeVisible();
  await app.screenshot('workspace-ai-history-import');
});
