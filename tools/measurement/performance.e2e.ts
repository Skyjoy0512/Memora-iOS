import { execFileSync } from 'node:child_process';
import { createHash, randomUUID } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, tapControl, tapTab } from '../../tests/ui-helpers';
import { isolatedDatabase, readMeetings, sql } from '../../tests/sqlite-fixture-helpers';

type PerfEntry = { id: string; name: string; milliseconds: number; count?: number; recordedAt: number; build: string; device: string };

function sqlStream(database: string, statement: string) {
  execFileSync('/usr/bin/sqlite3', ['-cmd', '.timeout 5000', database], { input: statement, encoding: 'utf8', timeout: 120_000, maxBuffer: 64 * 1024 * 1024 });
}

function hex(value: any): string {
  return Buffer.from(JSON.stringify(value), 'utf8').toString('hex');
}

function nowRef(): number {
  return Date.now() / 1000 - 978_307_200;
}

async function sleep(ms: number) { await new Promise(resolve => setTimeout(resolve, ms)); }

// The simulator's keyboard window can replace the app's accessibility snapshot
// right after a search field is tapped. Confirm the field is focused before
// typing, and retry only from a cleared field when focus was lost transiently;
// an assertion or input regression still fails the run.
async function typeIntoField(input: any, text: string) {
  await expect(input).toBeVisible();
  let lastError: unknown
  for (let attempt = 0; attempt < 4; attempt++) {
    await input.tap();
    try {
      await expect(input).toBeFocused({ timeout: 2_000 });
    } catch (error) {
      lastError = error;
      await sleep(150);
      continue;
    }
    try {
      await input.pressSequentially(text);
      await expect(input).toHaveValue(text);
      return;
    } catch (error) {
      lastError = error;
      await input.fill('');
      await sleep(150);
    }
  }
  throw lastError instanceof Error ? lastError : new Error(`search input never stayed focused for ${text}`);
}

function readLog(database: string): PerfEntry[] {
  const raw = sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraPerformanceLog';");
  return raw ? JSON.parse(raw) : [];
}

async function logSince(database: string, since: number, waitFor?: string, timeoutMs = 8_000): Promise<PerfEntry[]> {
  const deadline = Date.now() + timeoutMs;
  let entries: PerfEntry[] = [];
  while (Date.now() < deadline) {
    entries = readLog(database).filter(entry => entry.recordedAt >= since);
    if (entries.length > 0 && (!waitFor || entries.some(entry => entry.name === waitFor))) return entries;
    await sleep(150);
  }
  return entries;
}

function seedDataset(size: 'small' | 'medium' | 'large' | 'xlarge', textPercent: number) {
  const shape = size === 'small' ? { meetings: 50, sources: 15, documents: 6, chats: 8, tasks: 12, aiMessages: 100 }
    : size === 'medium' ? { meetings: 500, sources: 150, documents: 30, chats: 80, tasks: 60, aiMessages: 1_000 }
    : size === 'large' ? { meetings: 5_000, sources: 1_000, documents: 120, chats: 300, tasks: 400, aiMessages: 10_000 }
    : { meetings: 10_000, sources: 3_000, documents: 240, chats: 600, tasks: 800, aiMessages: 30_000 };
  const textSources = Math.max(1, Math.round(shape.sources * textPercent / 100));
  const now = nowRef();
  const base = now - 3600;
  const folder = (id: string, name: string, parentFolderID: string | null, sortOrder: number) => ({
    id, name, symbol: 'folder', parentFolderID: parentFolderID ?? undefined, sortOrder,
    includesSubfoldersInAI: true, isFavorite: false, createdAt: base - 7200, updatedAt: base - 100,
  });
  const rootID = randomUUID(), childA = randomUUID(), childB = randomUUID(), grandchildID = randomUUID();
  const spaces = [
    folder(rootID, '性能ルート', null, 0),
    folder(childA, '性能子A', rootID, 0),
    folder(childB, '性能子B', rootID, 1),
    folder(grandchildID, '性能孫', childA, 0),
    ...Array.from({ length: 5 }, (_, index) => folder(randomUUID(), `空削除 ${index}`, null, index + 1)),
  ];
  const folderIDs = [rootID, childA, childB, grandchildID];
  const privacy = { classification: 'unknown', allowsCloudAI: false, allowsAutomaticAgentAccess: false, allowsAutomaticWebhook: false, allowsTeamSharing: false, updatedAt: now };
  const longJapanese = '来期の事業計画と予算配分について、各部署の担当者が確認し、来週の定例会で承認する予定です。';
  const meetingList: any[] = [];
  for (let i = 0; i < shape.meetings; i++) {
    const primary = i % 17 === 0 ? null : folderIDs[i % folderIDs.length];
    const extra = i % 5 === 0 ? folderIDs[(i + 1) % folderIDs.length] : null;
    const transcript = Array.from({ length: 4 }, (_, segment) => ({
      id: randomUUID(), speaker: segment % 2 === 0 ? '話者A' : '話者B', speakerIsCertain: true,
      timestamp: segment * 45, endTime: segment * 45 + 40,
      text: `${i}件目 セグメント${segment} ${longJapanese} ${i % 3 === 0 ? '予算の承認' : '納期の確認'}`,
    }));
    if (i === 0) transcript[0].text += ' 本文固有語';
    meetingList.push({
      id: randomUUID(), title: i % 29 === 0 ? `長い日本語タイトル：来期の事業計画と予算配分および担当者別の確認事項 ${i}` : `会議 ${i} ${i % 3 === 0 ? '予算' : '進捗'}${i % 4 === 0 ? ' needle' : ''}`,
      createdAt: base + i, updatedAt: base + i, duration: 1800, source: 'recording', status: { ready: {} },
      summary: `会議 ${i} の要約です。予算と納期を確認しました。${i % 5 === 0 ? ' needle' : ''}`, keyPoints: ['予算'], decisions: ['承認'], openQuestions: ['納期'],
      transcript, spaceID: primary ?? undefined, additionalSpaceIDs: extra ? [extra] : undefined,
      libraryVisibility: 'visible', privacy,
    });
  }
  const textRefs: string[] = [];
  const sources: any[] = [];
  for (let i = 0; i < shape.sources; i++) {
    const primary = folderIDs[i % folderIDs.length];
    const extra = i % 7 === 0 ? folderIDs[(i + 2) % folderIDs.length] : null;
    const textSource = i < textSources;
    const ref = textSource ? `perf-source-${size}-${i}.json` : undefined;
    if (ref) textRefs.push(ref);
    sources.push({
      id: randomUUID(), projectID: primary, additionalProjectIDs: extra ? [extra] : undefined,
      libraryVisibility: 'visible', kind: 'note',
      title: textSource ? `本文資料 ${i}` : (i % 11 === 0 ? `同名資料 ${i % 3}` : `資料 ${i}`),
      summary: `資料 ${i} の概要です。${i % 4 === 0 ? '予算の参考' : '進捗の参考'}${i % 5 === 0 ? ' needle' : ''}`,
      localFileReference: ref, extractedTextReference: ref, contentFingerprint: ref ? `fp-${size}-${i}` : undefined,
      createdAt: base + i, updatedAt: base + i, processingStatus: 'ready', textCoverage: 'complete', privacy,
    });
  }
  const documents: any[] = [];
  for (let i = 0; i < shape.documents; i++) {
    const id = randomUUID();
    documents.push({
      id, title: i % 9 === 0 ? `同名資料 ${i % 3}` : `成果物 ${i}`, kind: 'document',
      markdown: `# 成果物 ${i}\n\n予算と納期の整理。${longJapanese}`, slides: [],
      spaceID: folderIDs[i % folderIDs.length], createdAt: base + i, updatedAt: base + i, libraryVisibility: 'visible',
    });
  }
  const tasks: any[] = [];
  for (let i = 0; i < shape.tasks; i++) {
    tasks.push({
      id: randomUUID(), title: `タスク ${i} ${i % 2 === 0 ? '予算確認' : '納期確認'}`,
      meetingID: meetingList[i % meetingList.length].id, assignee: '担当者', dueDate: now - 86400 * (i % 2 === 0 ? 1 : -3),
      isCompleted: i % 9 === 0, remindsAtDue: false,
    });
  }
  const chats: any[] = [];
  for (let i = 0; i < shape.chats; i++) {
    chats.push({
      id: randomUUID(), projectID: folderIDs[i % folderIDs.length], title: `チャット ${i}`,
      createdAt: base + i, updatedAt: base + i,
      messages: [
        { id: randomUUID(), role: 'user', text: `チャット ${i} の質問です。予算は？`, createdAt: base + i, citations: [] },
        { id: randomUUID(), role: 'assistant', text: `チャット ${i} の回答です。${longJapanese}`, createdAt: base + i + 1, citations: [] },
      ],
    });
  }
  const aiHistory = Array.from({ length: shape.aiMessages }, (_, i) => ({
    id: randomUUID(), question: `履歴の質問 ${i}。予算と納期を確認しますか？`,
    answer: `履歴の回答 ${i}。${longJapanese}${i % 5 === 0 ? ' needle' : ''}`,
    scopeLabel: 'すべての記録', engineLabel: '端末内AI', modelLabel: 'system',
    createdAt: base + i,
  }));
  const knowledgeCount = size === 'small' ? 150 : size === 'medium' ? 600 : size === 'large' ? 2_000 : 4_000;
  const knowledge: any[] = [];
  for (let i = 0; i < knowledgeCount; i++) {
    const itemID = randomUUID();
    const evidenceID = randomUUID();
    const meeting = meetingList[i % meetingList.length];
    const status = i % 7 === 0 ? 'unresolved' : 'active';
    const kind = i % 7 === 0 ? 'openQuestion' : 'decision';
    const effectiveAt = base + i * 10;
    knowledge.push({
      kind: 'item', id: itemID, subjectKey: `topic-${i}`, subject: `論点 ${i}`,
      currentValue: `予算と納期の決定 ${i}`, status, reviewState: 'unreviewed', origin: 'summaryExtraction',
      createdAt: effectiveAt, updatedAt: effectiveAt, effectiveAt,
      evidenceIDs: [evidenceID], eventIDs: [], relatedPersonIDs: [], relatedTaskIDs: [],
      sourceIDs: [meeting.id], revision: 1,
    });
    knowledge.push({
      kind: 'evidence', id: evidenceID, sourceType: 'meeting', sourceID: meeting.id,
      excerpt: `会議 ${i % meetingList.length} の根拠`, sourceRevision: 'r1', recordedAt: meeting.createdAt,
      extractionVersion: 1,
    });
    knowledge.push({
      kind: 'event', id: randomUUID(), knowledgeItemID: itemID, eventType: 'established',
      newValue: `予算と納期の決定 ${i}`, effectiveAt, observedAt: effectiveAt,
      evidenceIDs: [evidenceID], origin: 'summaryExtraction', reviewState: 'unreviewed', revision: 1,
    });
  }
  return { shape: { ...shape, textSources, textPercent }, spaces, meetings: meetingList, sources, documents, tasks, chats, aiHistory, textRefs, rootID, childA, childB, grandchildID, knowledge };
}

const querySourceOnly = 'sourceonly';

function writeSeed(database: string, seed: ReturnType<typeof seedDataset>, size: string) {
  sql(database, 'DELETE FROM documents;');
  const statements: string[] = ['BEGIN IMMEDIATE;'];
  const documents = [
    ['memoraSpaces', seed.spaces],
    ['memoraProjectSources.v2', seed.sources],
    ['memoraDocuments', seed.documents],
    ['memoraTasks', seed.tasks],
    ['memoraProjectChats.v2', seed.chats],
    ['memoraAIHistory', seed.aiHistory],
  ];
  for (const [key, value] of documents) {
    statements.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('${key}',X'${hex(value)}',0);`);
  }
  const manifestIds: string[] = [];
  for (const record of seed.meetings) {
    const payload = Buffer.from(JSON.stringify(record));
    const row = Buffer.concat([createHash('sha256').update(payload).digest(), payload]);
    const id = String(record.id).toLowerCase();
    manifestIds.push(id);
    statements.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memora.meeting.${id}',X'${row.toString('hex')}',0);`);
  }
  const manifest = Buffer.from(JSON.stringify({ schemaVersion: 1, ids: manifestIds }));
  statements.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memora.meetings.archive.v1',X'${manifest.toString('hex')}',0);`);
  for (const row of seed.knowledge) {
    const prefix = row.kind === 'item' ? 'item' : row.kind === 'evidence' ? 'evidence' : 'event';
    const payload = { ...row };
    delete payload.kind;
    statements.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraKnowledge.v1.${prefix}.${String(row.id).toLowerCase()}',X'${hex(payload)}',0);`);
  }
  statements.push(`INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraKnowledge.v1.generation',X'${Buffer.from('0').toString('hex')}',0);`);
  statements.push('COMMIT;');
  sqlStream(database, statements.join('\n'));

  const workspace = join(dirname(database), 'WorkspaceFiles');
  mkdirSync(workspace, { recursive: true });
  for (let i = 0; i < seed.textRefs.length; i++) {
    writeFileSync(join(workspace, seed.textRefs[i]), JSON.stringify([
      { text: `本文資料 ${i} の本文です。本文固有語 と 予算 を含みます。${querySourceOnly} ` + ' 日本語の長文確認。'.repeat(20) },
    ]));
  }
}

async function createMarkerFolder(app: any, device: any, screen: any) {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = 'PerfSeed-' + randomUUID().slice(0, 8);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await screen.getByPlaceholder('例：開発定例会').fill(marker);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  return { marker, database };
}

async function batchLog(database: string, since: number, waitFor?: string) {
  await sleep(1400);
  return await logSince(database, since, waitFor);
}

async function openRootFolder(screen: any) {
  const folder = screen.getByRole('button', { name: /^性能ルート、/ }).first();
  await expect(folder).toBeVisible();
  await folder.tap();
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
}

async function cycleTrial(count: number, work: (index: number) => Promise<void>) {
  const times: number[] = [];
  for (let i = 0; i < count; i++) {
    const started = performance.now();
    await work(i);
    times.push(performance.now() - started);
  }
  return times;
}

function writeResult(name: string, payload: any) {
  const output = process.env.MEMORA_PERF_OUTPUT;
  const file = output ? join(output, `${name}.json`) : join(process.cwd(), '.e2e', `${name}-${Date.now()}.json`);
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, JSON.stringify(payload, null, 2));
  console.log('PERF_RESULT=' + file);
}

async function measureDataset(size: 'small' | 'medium' | 'large' | 'xlarge', app: any, device: any, screen: any) {
  const { database, marker } = await createMarkerFolder(app, device, screen);
  const textPercent = Number(process.env.MEMORA_PERF_TEXT_PERCENT ?? '10');
  if (![10, 50, 100].includes(textPercent)) throw new Error('MEMORA_PERF_TEXT_PERCENT must be 10, 50 or 100');
  const seed = seedDataset(size, textPercent);
  await device.closeApp();
  writeSeed(database, seed, size);

  const result: any = { dataset: size, shape: seed.shape, launch: [], batches: {}, link: { marker }, ui: {} };
  const launches = Number(process.env.MEMORA_PERF_LAUNCHES ?? '20');
  const loops = Number(process.env.MEMORA_PERF_LOOPS ?? '20');
  const heavyLoops = Number(process.env.MEMORA_PERF_UI_LOOPS ?? '10');
  const homeCycles = Number(process.env.MEMORA_PERF_HOME_CYCLES ?? '4');
  const sourceTextTimeout = Number(process.env.MEMORA_PERF_SEARCH_TIMEOUT_MS ?? '15000');

  // Cold/warm launch samples. Each launch reads the persisted log once the
  // startup entry is present; nothing is inferred from the driver timing.
  for (let i = 0; i < launches; i++) {
    const since = nowRef();
    await app.restart();
    await requireRootMenu(app, screen);
    const entries = await logSince(database, since, '起動（準備完了まで）');
    result.launch.push(entries.filter(entry => entry.name.startsWith('起動（')));
  }

  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByTestId('library.options')).toBeVisible();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');

  // Home search: no-match query repeated; typing and clearing are separate
  // operations so the log holds the real matching samples.
  {
    await tapControl(screen.getByRole('button', { name: '議事録を検索', exact: true }).first());
    const input = screen.getByTestId('collection.search.input');
    await expect(input).toBeVisible();
    const searchCycles = Number(process.env.MEMORA_PERF_SEARCH_CYCLES ?? '3');
    const since = nowRef();
    for (let cycle = 0; cycle < homeCycles; cycle++) {
      await typeIntoField(input, 'zzzzzz');
      await expect(screen.getByText('見つかりませんでした', { exact: true }).first()).toBeVisible();
      const clear = screen.getByLabel('検索語を消去').first();
      await expect(clear).toBeVisible();
      await clear.tap();
      await expect(screen.getByLabel('検索語を消去')).toHaveCount(0);
    }
    result.batches.homeNoMatch = await batchLog(database, since, '検索（ホーム照合）');
    const clearTimes = await cycleTrial(homeCycles, async () => {
      await typeIntoField(input, 'needle');
      await expect(screen.getByRole('button', { name: /needle/ }).first()).toBeVisible();
      const clear = screen.getByLabel('検索語を消去').first();
      await expect(clear).toBeVisible();
      await clear.tap();
      await expect(screen.getByLabel('検索語を消去')).toHaveCount(0);
    });
    result.ui.homeClear = clearTimes;
    result.batches.homeMatch = await batchLog(database, since);
    // Confirm Japanese input still works after the traffic, without timing it.
    await typeIntoField(input, '予算');
    await expect(screen.getByRole('button', { name: /予算/ }).first()).toBeVisible();
    await tapControl(screen.getByTestId('collection.search.cancel'));
    await expect(input).not.toBeVisible();
  }
  await expect(screen.getByTestId('root.tab.home')).toBeVisible();

  // Tab travel Home -> Library -> Home plus Ask AI visits.
  {
    const since = nowRef();
    const times = await cycleTrial(loops, async (index) => {
      const target = index % 2 === 0 ? 'root.tab.files' : 'root.tab.home';
      if (index % 2 === 0) {
        await screen.getByTestId(target).tap();
        await expect(screen.getByTestId('library.options')).toBeVisible();
      } else {
        await screen.getByTestId('root.tab.home').tap();
        await expect(screen.getByTestId('root.tab.home')).toBeSelected();
      }
    });
    result.ui.tabTravel = times;
    result.batches.tabTravel = await batchLog(database, since);
    await screen.getByTestId('root.tab.askAI').tap();
    await expect(screen.getByTestId('root.tab.askAI')).toBeSelected();
    await screen.getByTestId('root.tab.home').tap();
    await expect(screen.getByTestId('root.tab.home')).toBeSelected();
  }

  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByTestId('library.options')).toBeVisible();

  // Folder detail open/back.
  {
    const since = nowRef();
    const times = await cycleTrial(heavyLoops, async () => {
      await openRootFolder(screen);
      await screen.getByTestId('BackButton').first().tap();
      await expect(screen.getByTestId('library.options')).toBeVisible();
    });
    result.ui.folderOpenBack = times;
    result.batches.folderOpenBack = await batchLog(database, since);

    await openRootFolder(screen);
    result.ui.folderScroll = await cycleTrial(loops, async (index) => {
      const upward = index % 2 === 0;
      await screen.swipe({ from: { x: 220, y: upward ? 650 : 250 }, to: { x: 220, y: upward ? 250 : 650 }, duration: 280 });
    });
    // Grid/list toggle on the root folder list after returning to the root.
    await screen.getByTestId('BackButton').first().tap();
    await expect(screen.getByTestId('library.options')).toBeVisible();
    result.ui.displayMode = await cycleTrial(heavyLoops, async (index) => {
      await screen.getByTestId('library.options').tap();
      const label = index % 2 === 0 ? 'リスト表示' : 'グリッド表示';
      const button = screen.getByRole('button', { name: label, exact: true });
      await expect(button).toBeVisible();
      await button.tap();
    });
  }

  // Library-wide search with source text matching: fill/clear 20 times.
  {
    await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }).first());
    const input = screen.getByTestId('collection.search.input');
    await expect(input).toBeVisible();
    const since = nowRef();
    const searchCycles = Number(process.env.MEMORA_PERF_SEARCH_CYCLES ?? '3');
    result.ui.librarySearch = await cycleTrial(searchCycles, async () => {
      await typeIntoField(input, 'sourceonly');
      await expect(screen.getByRole('button', { name: /^本文資料 / }).first()).toBeVisible({ timeout: sourceTextTimeout });
      const clear = screen.getByLabel('検索語を消去').first();
      await expect(clear).toBeVisible();
      await clear.tap();
      await expect(screen.getByLabel('検索語を消去')).toHaveCount(0);
    });
    result.batches.librarySearch = await batchLog(database, since);
    await tapControl(screen.getByTestId('collection.search.cancel'));
    await expect(input).not.toBeVisible();
  }

  // Folder search with the same query.
  {
    await openRootFolder(screen);
    await tapControl(screen.getByRole('button', { name: '検索', exact: true }).first());
    const input = screen.getByTestId('collection.search.input');
    await expect(input).toBeVisible();
    const since = nowRef();
    const searchCycles = Number(process.env.MEMORA_PERF_SEARCH_CYCLES ?? '3');
    result.ui.folderSearch = await cycleTrial(searchCycles, async () => {
      await typeIntoField(input, 'sourceonly');
      await expect(screen.getByRole('button', { name: /^本文資料 / }).first()).toBeVisible({ timeout: sourceTextTimeout });
      const clear = screen.getByLabel('検索語を消去').first();
      await expect(clear).toBeVisible();
      await clear.tap();
      await expect(screen.getByLabel('検索語を消去')).toHaveCount(0);
    });
    result.batches.folderSearch = await batchLog(database, since);
    await tapControl(screen.getByTestId('collection.search.cancel'));
    await tapControl(screen.getByTestId('BackButton').first());
    await expect(screen.getByTestId('library.options')).toBeVisible();
  }

  // Project chat rename saves the whole chat collection; repeat on the root
  // folder's first chat and record the JSON/queue/SQLite split.
  {
    await openRootFolder(screen);
    await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }).first());
    const chatIndex = Math.floor((seed.shape.chats - 1) / 4) * 4;
    const chatTitle = `チャット ${chatIndex}`;
    const row = screen.getByRole('button', { name: new RegExp('^' + chatTitle) }).first();
    await expect(row).toBeVisible();
    const since = nowRef();
    const repeats = Number(process.env.MEMORA_PERF_CHAT_SAVES ?? '5');
    result.ui.chatRename = await cycleTrial(repeats, async () => {
      const current = screen.getByRole('button', { name: new RegExp('^' + chatTitle) }).first();
      await current.longPress({ duration: 800 });
      await tapControl(screen.getByRole('button', { name: '名前を変更', exact: true }).first());
      await expect(screen.getByPlaceholder('チャット名')).toBeVisible();
      await screen.getByRole('button', { name: '保存', exact: true }).first().tap();
      await expect(screen.getByPlaceholder('チャット名')).not.toBeVisible();
    });
    result.batches.chatSave = await batchLog(database, since, '保存（プロジェクトチャット）');
    await tapControl(screen.getByTestId('BackButton').first());
    await expect(screen.getByTestId('library.options')).toBeVisible();
  }

  // Empty folder deletion: only the folder document should need encoding
  // when nothing else changed.
  {
    const repeats = Number(process.env.MEMORA_PERF_DELETES ?? '5');
    const since = nowRef();
    result.ui.folderDelete = await cycleTrial(repeats, async (index) => {
      const name = `空削除 ${index}`;
      await screen.getByLabel(`${name}の操作`).first().tap();
      const deleteButton = screen.getByRole('button', { name: '削除', exact: true }).first();
      await expect(deleteButton).toBeVisible();
      await deleteButton.tap();
      await screen.getByRole('button', { name: '削除', exact: true }).last().tap();
      await expect(screen.getByText(name, { exact: true })).toHaveCount(0);
    });
    result.batches.folderDelete = await batchLog(database, since, '削除（フォルダ削除）');
  }

  writeResult(`perf-${size}-${process.env.MEMORA_PERF_TAG ?? 'run'}`, result);
}

test('measurement: small synthetic library (50/15)', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await measureDataset('small', app, device, screen);
});

test('measurement: medium synthetic library (500/150)', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await measureDataset('medium', app, device, screen);
});

test('measurement: large synthetic library (5000/1000)', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await measureDataset('large', app, device, screen);
});

test('measurement: xlarge synthetic library (10000/3000)', { timeout: 1_800_000 }, async ({ app, device, screen }) => {
  await measureDataset('xlarge', app, device, screen);
});
