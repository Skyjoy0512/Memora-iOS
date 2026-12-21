import { execFileSync } from 'node:child_process';
import { createHash, randomUUID } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, tapControl, tapTab } from '../../tests/ui-helpers';
import { isolatedDatabase, sql } from '../../tests/sqlite-fixture-helpers';


function sqlStream(database: string, statement: string) {
  execFileSync('/usr/bin/sqlite3', ['-cmd', '.timeout 5000', database], { input: statement, encoding: 'utf8', timeout: 120_000, maxBuffer: 64 * 1024 * 1024 });
}
function writeMeetingsStream(database: string, records: any[]) {
  const statements = ['BEGIN IMMEDIATE;'];
  const ids: string[] = [];
  for (const record of records) {
    const payload = Buffer.from(JSON.stringify(record));
    const row = Buffer.concat([createHash('sha256').update(payload).digest(), payload]);
    const id = String(record.id).toLowerCase();
    ids.push(id);
    statements.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memora.meeting.${id}',X'${row.toString('hex')}',0);`);
  }
  const manifest = Buffer.from(JSON.stringify({ schemaVersion: 1, ids }));
  statements.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memora.meetings.archive.v1',X'${manifest.toString('hex')}',0);`);
  statements.push('COMMIT;');
  sqlStream(database, statements.join('\n'));
}

function sleep(ms: number) { return new Promise(resolve => setTimeout(resolve, ms)); }
async function cycle(ms: number, work: () => Promise<void>) { await work(); await sleep(ms); }

test('measurement: large dataset memory peak while browsing and searching', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'PerfMem-' + randomUUID().slice(0, 8);
  const rootName = `メモリ計測ルート ${marker}`;
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await screen.getByPlaceholder('例：開発定例会').fill(rootName);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const container = execFileSync('xcrun', ['simctl', 'get_app_container', 'CDC5F8B7-C2CB-458C-B04A-DA3DABFD488E', identity.bundleId!, 'data'], { encoding: 'utf8' }).trim();
  const simulator = database.match(/\/Devices\/([A-F0-9-]{36})\/data\//i)?.[1];
  if (!simulator) throw new Error('Missing simulator');
  await device.closeApp();

  const base = Date.now() / 1000 - 978307200;
  const root = { id: randomUUID(), name: rootName, symbol: 'folder', sortOrder: 0,
    includesSubfoldersInAI: true, createdAt: base - 7200, updatedAt: base - 7200 };
  const child = { id: randomUUID(), name: 'メモリ子フォルダ', symbol: 'folder', parentFolderID: root.id,
    sortOrder: 0, includesSubfoldersInAI: true, createdAt: base - 7100, updatedAt: base - 7100 };
  const long = '来期の事業計画と予算配分について関係者が確認し、来週の定例会で承認する予定です。';
  const meetings: any[] = [];
  for (let i = 0; i < 5_000; i++) {
    meetings.push({
      id: randomUUID(), title: i % 29 === 0 ? `長い日本語議事録 ${i}` : `議事録 ${i} ${i % 2 === 0 ? '予算' : '進捗'}`,
      createdAt: base - i * 10, updatedAt: base - i * 10, duration: 1200, source: 'recording',
      status: { ready: {} }, summary: `要約 ${i} ${long}`,
      keyPoints: ['要点'], decisions: ['決定'], openQuestions: ['確認'], transcript: Array.from({ length: 3 }, (_, s) => ({
        id: randomUUID(), speaker: '話者', speakerIsCertain: true, timestamp: s * 30, text: `${i}-${s} ${long}`,
      })), spaceID: i % 3 === 0 ? root.id : child.id, libraryVisibility: 'visible',
    });
  }
  const sources: any[] = [];
  for (let i = 0; i < 1_000; i++) sources.push({
    id: randomUUID(), projectID: i % 2 === 0 ? root.id : child.id, libraryVisibility: 'visible', kind: 'note',
    title: i % 11 === 0 ? `同名資料 ${i % 3}` : `資料 ${i}`, summary: `資料の概要 ${i} ${long}`,
    createdAt: base - i, updatedAt: base - i, processingStatus: 'ready', textCoverage: 'complete',
    privacy: { classification: 'unknown', allowsCloudAI: false, allowsAutomaticAgentAccess: false,
      allowsAutomaticWebhook: false, allowsTeamSharing: false, updatedAt: base },
  });
  const documents = Array.from({ length: 120 }, (_, i) => ({
    id: randomUUID(), title: `成果物 ${i}`, kind: 'document', markdown: `# 成果物 ${i}\n${long}${long}`,
    slides: [], spaceID: i % 2 === 0 ? root.id : child.id, createdAt: base - i, updatedAt: base - i, libraryVisibility: 'visible',
  }));
  const tasks = Array.from({ length: 400 }, (_, i) => ({
    id: randomUUID(), title: `タスク ${i}`, meetingID: meetings[i].id, assignee: '担当',
    dueDate: base - (i % 2 === 0 ? 86400 : -86400), isCompleted: i % 9 === 0, remindsAtDue: false,
  }));
  const chats = Array.from({ length: 300 }, (_, i) => ({
    id: randomUUID(), projectID: root.id, title: `チャット ${i}`, createdAt: base - i, updatedAt: base - i,
    messages: [{ id: randomUUID(), role: 'user', text: `質問 ${i}`, createdAt: base - i, citations: [] }],
  }));
  const knowledge: string[] = [];
  for (let i = 0; i < 2_000; i++) {
    const itemID = randomUUID(), evidenceID = randomUUID(), meeting = meetings[i % meetings.length];
    const effectiveAt = base - i * 5;
    for (const row of [
      { kind: 'item', id: itemID, subjectKey: `topic-${i}`, subject: `論点 ${i}`, currentValue: `予算と納期の決定 ${i}`,
        status: i % 7 === 0 ? 'unresolved' : 'active', reviewState: 'unreviewed', origin: 'summaryExtraction',
        createdAt: effectiveAt, updatedAt: effectiveAt, effectiveAt, evidenceIDs: [evidenceID], eventIDs: [],
        relatedPersonIDs: [], relatedTaskIDs: [], sourceIDs: [meeting.id], revision: 1 },
      { kind: 'evidence', id: evidenceID, sourceType: 'meeting', sourceID: meeting.id,
        excerpt: `根拠 ${i}`, sourceRevision: 'r1', recordedAt: meeting.createdAt, extractionVersion: 1 },
      { kind: 'event', id: randomUUID(), knowledgeItemID: itemID, eventType: 'established',
        newValue: `予算と納期の決定 ${i}`, effectiveAt, observedAt: effectiveAt, evidenceIDs: [evidenceID],
        origin: 'summaryExtraction', reviewState: 'unreviewed', revision: 1 },
    ]) {
      const payload = { ...row }; delete (payload as any).kind;
      const prefix = row.kind === 'item' ? 'item' : row.kind === 'evidence' ? 'evidence' : 'event';
      knowledge.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraKnowledge.v1.${prefix}.${String(row.id).toLowerCase()}',X'${Buffer.from(JSON.stringify(payload)).toString('hex')}',0);`);
    }
  }
  sql(database, 'DELETE FROM documents;');
  writeMeetingsStream(database, meetings);
  const statements = ['BEGIN IMMEDIATE;'];
  for (const [key, value] of [['memoraSpaces', [root, child]], ['memoraProjectSources.v2', sources],
    ['memoraDocuments', documents], ['memoraTasks', tasks], ['memoraProjectChats.v2', chats]]) {
    statements.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('${key}',X'${Buffer.from(JSON.stringify(value)).toString('hex')}',0);`);
  }
  statements.push(...knowledge);
  statements.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraKnowledge.v1.generation',X'${Buffer.from('0').toString('hex')}',0);`);
  statements.push('COMMIT;');
  sqlStream(database, statements.join('\n'));

  await app.restart();
  await requireRootMenu(app, screen);
  const jobs = execFileSync('xcrun', ['simctl', 'spawn', simulator, 'launchctl', 'list'], { encoding: 'utf8' });
  const bundle = identity.bundleId!.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const pids = [...jobs.matchAll(new RegExp(`^(\\d+)\\s+\\S+\\s+UIKitApplication:${bundle}\\[.*$`, 'gm'))];
  if (pids.length !== 1) throw new Error('Cannot find isolated app process');
  const pid = Number(pids[0][1]);
  const rss: number[] = [];
  const sample = () => {
    try {
      const value = execFileSync('/bin/ps', ['-p', String(pid), '-o', 'rss='], { encoding: 'utf8', timeout: 5_000 }).trim();
      if (value) rss.push(Number(value));
    } catch { /* process may be restarting */ }
  };
  const timer = setInterval(sample, 120);
  sample();
  await sleep(700);
  sample();
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByRole('button', { name: new RegExp('^' + rootName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '、') }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + rootName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await sleep(400); sample();
  await cycle(400, async () => { await screen.swipe({ from: { x: 220, y: 650 }, to: { x: 220, y: 250 }, duration: 300 }); });
  await cycle(400, async () => { await screen.swipe({ from: { x: 220, y: 250 }, to: { x: 220, y: 650 }, duration: 300 }); });
  await tapControl(screen.getByRole('button', { name: '検索', exact: true }).first());
  const input = screen.getByTestId('collection.search.input');
  await input.fill('該当なしメモリ');
  await sleep(600); sample();
  await tapControl(screen.getByLabel('検索語を消去').first());
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await sleep(500);
  clearInterval(timer);
  sample();
  const max = Math.max(...rss), min = Math.min(...rss);
  const baseline = rss.slice(0, Math.max(1, Math.min(4, rss.length)));
  const output = {
    samples: rss.length, minRssKiB: min, maxRssKiB: max,
    baselineMedianKiB: baseline.sort((a, b) => a - b)[Math.floor(baseline.length / 2)],
    deltaPeakKiB: max - Math.min(...rss),
    meetings: 5_000, sources: 1_000, notes: 'host process RSS sampled with /bin/ps; simulator only',
  };
  const file = process.env.MEMORA_PERF_OUTPUT
    ? join(process.env.MEMORA_PERF_OUTPUT, `memory-${process.env.MEMORA_PERF_TAG ?? 'run'}.json`)
    : join(process.cwd(), '.e2e', `memory-${Date.now()}.json`);
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, JSON.stringify({ ...output, samplesKiB: rss }, null, 2));
  console.log('PERF_MEMORY=' + JSON.stringify(output));
});
