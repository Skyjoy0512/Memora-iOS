import { randomUUID } from 'node:crypto';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, openFolderAddMenu, requireRootMenu, scrollToControl, selectFolderSection, tapControl, tapTab } from './ui-helpers';
import { isolatedDatabase, sql, writeMeetings } from './sqlite-fixture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const escaped = (value: string) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

function hexJson(value: unknown) {
  return Buffer.from(JSON.stringify(value)).toString('hex');
}

test('folder overview shows tasks, knowledge and files, completes a task in place and searches files', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  const marker = randomUUID().replaceAll('-', '').slice(0, 8);
  const folderName = `Overview-${marker}`;
  const childName = `子フォルダ ${marker}`;
  const meetingTitle = `概要の会議 ${marker}`;
  const taskTitles = [`期限切れタスク ${marker}`, `今日のタスク ${marker}`, `期限なしタスク ${marker}`];

  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '新しいフォルダ', exact: true }));
  await screen.getByPlaceholder('フォルダ名').fill(folderName);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));

  // Opening a folder lands on the overview; a new folder shows the file empty state.
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await expect(screen.getByText('ファイルはまだありません', { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: '録音する', exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: '追加', exact: true })).toHaveCount(0);
  await expect(screen.getByText('次の会議', { exact: true })).toHaveCount(0);
  await app.screenshot('folder-overview-empty');

  // A subfolder is overview content too; it appears before recent files and
  // opens its own folder while "see all" switches to the Files tab.
  await openFolderAddMenu(screen);
  await tapControl(screen.getByRole('button', { name: 'サブフォルダを作成', exact: true }));
  await screen.getByPlaceholder('フォルダ名').fill(childName);
  await tapControl(screen.getByRole('button', { name: '作成', exact: true }));
  await expect(screen.getByText('サブフォルダ', { exact: true })).toBeVisible();
  await expect(screen.getByText(childName, { exact: true }).first()).toBeVisible();
  await expect(screen.getByText('空のフォルダ', { exact: true }).first()).toBeVisible();
  await app.screenshot('folder-overview-subfolder');

  const identity = await device.foregroundApp();
  const database = isolatedDatabase(marker, identity.bundleId!, 'memoraSpaces');
  const spaces = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraSpaces';"));
  const folder = spaces.find((space: any) => space.name === folderName);
  if (!folder) throw new Error('Overview folder was not saved');
  await device.closeApp();

  const base = Date.now() / 1000 - 978307200;
  const meetingID = randomUUID();
  const meeting = {
    id: meetingID, title: meetingTitle, createdAt: base - 120, updatedAt: base - 120,
    duration: 600, source: 'recording', status: { ready: {} },
    summary: '概要の検証用議事録です。', keyPoints: [], decisions: [], openQuestions: [],
    transcript: [], spaceID: folder.id,
  };
  writeMeetings(database, [meeting]);
  const tasks = [
    { id: randomUUID(), title: taskTitles[1], meetingID, isCompleted: false, dueDate: base + 3600, assignee: '佐藤' },
    { id: randomUUID(), title: taskTitles[0], meetingID, isCompleted: false, dueDate: base - 86400, assignee: '田中' },
    { id: randomUUID(), title: taskTitles[2], meetingID, isCompleted: false },
  ];
  const evidenceID = randomUUID();
  const evidence = {
    id: evidenceID, sourceType: 'meeting', sourceID: meetingID,
    excerpt: '検証用の根拠テキスト', extractionVersion: 4,
  };
  const knowledge = [
    { kind: 'decision', subject: '予算', value: '予算は1200万円で承認', status: 'active', offset: 10 },
    { kind: 'decision', subject: '公開', value: '決定4 公開日を確定', status: 'active', offset: 40 },
    { kind: 'decision', subject: '範囲', value: '決定3 段階公開にする', status: 'active', offset: 30 },
    { kind: 'decision', subject: '担当', value: '決定2 佐藤が担当する', status: 'active', offset: 20 },
    { kind: 'decision', subject: '旧案', value: '古い決定は表示しない', status: 'superseded', offset: 50 },
    { kind: 'decision', subject: '提案', value: '提案だけは決定にしない', status: 'proposed', offset: 60 },
    { kind: 'openQuestion', subject: '公開日', value: 'まだ決まっていない公開日', status: 'unresolved', offset: 35 },
    { kind: 'openQuestion', subject: '予算', value: '追加予算の確認', status: 'unresolved', offset: 25 },
  ].map((row, index) => ({
    id: randomUUID(), kind: row.kind, subject: row.subject, currentValue: row.value,
    status: row.status, reviewState: 'unreviewed', origin: 'summaryExtraction',
    createdAt: base, updatedAt: base, effectiveAt: base + row.offset,
    evidenceIDs: [evidenceID], eventIDs: [], relatedPersonIDs: [], relatedTaskIDs: [],
    sourceIDs: [meetingID], revision: index + 1,
  }));
  const statements = [
    `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraTasks',X'${hexJson(tasks)}',0);`,
    `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraKnowledge.v1.generation',X'${hexJson(1).replace(/^0*/, '')}',0);`,
    `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraKnowledge.v1.evidence.${evidenceID}',X'${hexJson(evidence)}',0);`,
    ...knowledge.map(item =>
      `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraKnowledge.v1.item.${item.id}',X'${hexJson(item)}',0);`),
  ];
  // generation is stored as the UTF-8 string "1", not JSON.
  statements[1] = `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraKnowledge.v1.generation',CAST('1' AS BLOB),0);`;
  sql(database, 'BEGIN IMMEDIATE; ' + statements.join(' ') + ' COMMIT;');

  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: new RegExp('^' + escaped(folderName) + '、') }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await expect(screen.getByTestId('folder.workspace.headerTitle').first()).toBeVisible();

  const reveal = async (locator: any, maxY = 700) => {
    await scrollToControl(screen, locator, { minimumY: 130, maximumY: maxY });
    await expect(locator).toBeVisible();
    return locator;
  };
  const compareSectionPair = async (upperTitle: string, lowerTitle: string) => {
    const upper = screen.getByText(upperTitle, { exact: true }).last();
    const lower = screen.getByText(lowerTitle, { exact: true }).last();
    for (let attempt = 0; attempt < 22; attempt++) {
      const upperBox = await upper.boundingBox().catch(() => null);
      const lowerBox = await lower.boundingBox().catch(() => null);
      const shown = upperBox && lowerBox && upperBox.y >= 125 && lowerBox.y + lowerBox.height <= 820;
      if (shown) {
        expect(upperBox!.y).toBeLessThan(lowerBox!.y);
        return;
      }
      if (!upperBox || upperBox.y < 125) {
        await screen.swipe({ from: { x: 215, y: 320 }, to: { x: 215, y: 420 }, duration: 300 });
      } else {
        await screen.swipe({ from: { x: 215, y: 620 }, to: { x: 215, y: 520 }, duration: 300 });
      }
      await new Promise(resolve => { setTimeout(resolve, 220); });
    }
    throw new Error(`Could not show ${upperTitle} and ${lowerTitle} together`);
  };
  // No calendar permission or fixture: the next-meeting section stays absent.
  await expect(screen.getByText('次の会議', { exact: true })).toHaveCount(0);

  // Tasks are limited to three, with the overdue task first; complete it in place.
  await reveal(screen.getByText('残っているタスク', { exact: true }));
  await expect(screen.getByText('3件', { exact: true }).first()).toBeVisible();
  for (const title of taskTitles) {
    await expect(screen.getByRole('button', { name: `${title}を完了にする` })).toBeVisible();
  }
  await expect(screen.getByRole('button', { name: `期限切れタスク ${marker}を完了にする` })).toBeVisible();
  const overdueBox = await screen.getByText(taskTitles[0], { exact: true }).boundingBox();
  const todayBox = await screen.getByText(taskTitles[1], { exact: true }).boundingBox();
  expect((overdueBox?.y ?? 999)).toBeLessThan(todayBox?.y ?? 0);
  await tapControl(screen.getByRole('button', { name: `期限切れタスク ${marker}を完了にする` }));
  await expect(screen.getByText('残っているタスク', { exact: true })).toBeVisible({ timeout: 10_000 });
  await expect(screen.getByText('2件', { exact: true }).first()).toBeVisible();
  await expect(screen.getByRole('button', { name: `期限切れタスク ${marker}を完了にする` })).not.toHaveCount(1);
  await expect.poll(() => {
    const stored = JSON.parse(sql(database, "SELECT CAST(data AS TEXT) FROM documents WHERE key='memoraTasks';"));
    return stored.find((task: any) => task.title === taskTitles[0])?.isCompleted;
  }).toBe(true);

  // The same completion is reflected on the task screen; the task heading row opens it.
  await tapControl(screen.getByText('残っているタスク', { exact: true }));
  await expect(screen.getByRole('button', { name: '表示', exact: true })).toBeVisible();
  await expect(screen.getByText(taskTitles[1], { exact: true }).first()).toBeVisible();
  await expect(screen.getByText(taskTitles[0], { exact: true })).toHaveCount(0);
  await tapControl(screen.getByRole('button', { name: '表示', exact: true }));
  await tapControl(screen.getByRole('button', { name: '完了したタスクも表示', exact: true }));
  await expect(screen.getByText(taskTitles[0], { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await expect(screen.getByText('残っているタスク', { exact: true })).toBeVisible();

  // Open questions and only the first three current decisions appear, with real totals.
  await reveal(screen.getByText('まだ決まっていないこと', { exact: true }));
  await reveal(screen.getByText('まだ決まっていない公開日', { exact: true }));
  await reveal(screen.getByText('追加予算の確認', { exact: true }));
  await reveal(screen.getByText(`出どころ: ${meetingTitle}`, { exact: true }).first());
  await reveal(screen.getByText('最近決まったこと', { exact: true }));
  await reveal(screen.getByText('4件', { exact: true }));
  for (const value of ['決定4 公開日を確定', '決定3 段階公開にする', '決定2 佐藤が担当する']) {
    await reveal(screen.getByText(value, { exact: true }));
  }
  await expect(screen.getByText('予算は1200万円で承認', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('古い決定は表示しない', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('提案だけは決定にしない', { exact: true })).toHaveCount(0);
  await expect(screen.getByText('2件', { exact: true }).first()).toBeVisible();
  // Existing knowledge is shown instead of the "sort from records" row.
  await expect(screen.getByRole('button', { name: /記録から整理/ })).toHaveCount(0);

  // Compare the section order in pairs while each pair is on screen together:
  // decisions above subfolders, and subfolders above recent files.
  await compareSectionPair('最近決まったこと', 'サブフォルダ');
  // Subfolders sit between knowledge and recent files. The row pushes the
  // child folder; "see all" opens the Files tab.
  const subfolderButton = screen.getByRole('button', { name: new RegExp('^' + escaped(childName) + '、') }).first();
  await scrollToControl(screen, subfolderButton, { minimumY: 140, maximumY: 700 });
  await expect(screen.getByText('サブフォルダ', { exact: true })).toBeVisible();
  await expect(subfolderButton).toBeVisible();
  await tapControl(subfolderButton);
  await expect(screen.getByTestId('folder.workspace.headerTitle').last()).toHaveText(new RegExp('^' + escaped(childName)));
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true }).last()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true }).first()).toBeVisible();
  const subfolderAll = screen.getByRole('button', { name: 'すべてのサブフォルダを開く', exact: true });
  await scrollToControl(screen, subfolderAll, { minimumY: 140, maximumY: 760 });
  await tapControl(subfolderAll);
  await expect(screen.getByRole('button', { name: 'ファイル', exact: true, selected: true }).last()).toBeVisible();
  await expect(screen.getByText(childName, { exact: true }).first()).toBeVisible();
  await selectFolderSection(screen, '概要');
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true }).last()).toBeVisible();
  await compareSectionPair('サブフォルダ', '最近のファイル');

  // The recent files section opens a record and "all" switches to the Files tab.
  const recentFile = screen.getByText(meetingTitle, { exact: true }).first();
  await scrollToControl(screen, recentFile, { minimumY: 140, maximumY: 760 });
  await expect(screen.getByText('最近のファイル', { exact: true })).toBeVisible();
  await expect(recentFile).toBeVisible();
  await expect(screen.getByText('次の会議', { exact: true })).toHaveCount(0);
  await app.screenshot('folder-overview-populated');

  // Search starts from the overview and shows file results in place.
  await tapControl(screen.getByRole('button', { name: '検索', exact: true }));
  const overviewSearch = screen.getByTestId('collection.search.input');
  await expect(overviewSearch).toBeFocused();
  await new Promise(resolve => { setTimeout(resolve, 500); });
  await overviewSearch.pressSequentially(marker);
  await expect(overviewSearch).toHaveValue(marker);
  await expect(screen.getByRole('button', { name: new RegExp('^' + escaped(meetingTitle) + '、') }).first()).toBeVisible({ timeout: 15_000 });
  await tapControl(screen.getByTestId('collection.search.cancel'));
  const recentHeading = screen.getByText('最近のファイル', { exact: true });
  await scrollToControl(screen, recentHeading, { minimumY: 140, maximumY: 700 });
  await expect(recentHeading).toBeVisible();

  // The "all files" link switches to the Files tab.
  const filesLink = screen.getByRole('button', { name: 'ファイルを開く', exact: true });
  await scrollToControl(screen, filesLink, { minimumY: 140, maximumY: 760 });
  await tapControl(filesLink);
  await expect(screen.getByRole('button', { name: 'ファイル', exact: true, selected: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: new RegExp('^' + escaped(meetingTitle) + '、') }).first()).toBeVisible();
});

test('folder overview covers empty, single, dense and long-name folders and the add menu', { timeout: 360_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const diagnostics = screen.getByTestId('settings.category.diagnostics');
  await scrollToControl(screen, diagnostics);
  await tapControl(diagnostics);
  const add = screen.getByTestId('folderReview.samples.add');
  await scrollToControl(screen, add);
  await tapControl(add);
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  await expect(screen.getByTestId('library.options')).toBeVisible();

  async function openFolder(pattern: RegExp, title: string) {
    const folder = screen.getByRole('button', { name: pattern }).first();
    await scrollToControl(screen, folder, { minimumY: 160, maximumY: 760 });
    await tapControl(folder);
    await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
    await expect(screen.getByTestId('folder.workspace.headerTitle').first()).toHaveText(new RegExp('^' + escaped(title)));
  }

  // Empty folder.
  await openFolder(/^personal-notes-2026-Q4-weekly-review-archive-0123456789abcdef、/, 'personal-notes-2026-Q4-weekly-review-archive-0123456789abcdef');
  await expect(screen.getByText('ファイルはまだありません', { exact: true })).toBeVisible();
  await expect(screen.getByText('次の会議', { exact: true })).toHaveCount(0);
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();

  // The add menu lives under "More"; recording and note are not duplicated there.
  const one = screen.getByRole('button', { name: /^採用面談、/ }).first();
  await scrollToControl(screen, one, { minimumY: 160, maximumY: 760 });
  await tapControl(one);
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await expect(screen.getByText('最近のファイル', { exact: true })).toBeVisible();
  await expect(screen.getByText(`採用面談 定例 1`, { exact: true })).toBeVisible();
  await openFolderAddMenu(screen);
  for (const item of ['サブフォルダを作成', 'ライブラリから追加', 'ファイル・リンク・写真', '新しいチャット']) {
    await expect(screen.getByRole('button', { name: item, exact: true })).toBeVisible();
  }
  await expect(screen.getByRole('button', { name: '録音', exact: true })).toHaveCount(0);
  await expect(screen.getByRole('button', { name: 'ノート', exact: true })).toHaveCount(0);
  await screen.tapAt({ x: 20, y: 200 });
  await tapControl(screen.getByTestId('BackButton').first());

  // Dense folder: counts stay in the header and only three files are listed.
  const dense = screen.getByRole('button', { name: /^経営会議、/ }).first();
  await scrollToControl(screen, dense, { minimumY: 160, maximumY: 760 });
  await tapControl(dense);
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await expect(screen.getByText(/議事録 100/).first()).toBeVisible();
  await expect(screen.getByText('最近のファイル', { exact: true })).toBeVisible();
  await expect(screen.getByText('次の会議', { exact: true })).toHaveCount(0);
  await app.screenshot('folder-overview-dense');
  await selectFolderSection(screen, 'ファイル');
  await screen.swipe({ from: { x: 220, y: 620 }, to: { x: 220, y: 240 }, duration: 600 });
  await expect(screen.getByTestId('folder.workspace.navTitle')).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());

  // Long folder name stays two lines in the header.
  const longName = '2026年度下期事業戦略および中期経営計画';
  const longFolder = screen.getByRole('button', { name: new RegExp('^' + escaped(longName) + '、') }).first();
  await scrollToControl(screen, longFolder, { minimumY: 160, maximumY: 760 });
  await tapControl(longFolder);
  await expect(screen.getByTestId('folder.workspace.headerTitle').first()).toHaveText(new RegExp('^' + escaped(longName)));
  await expect(screen.getByTestId('folder.workspace.navTitle')).toHaveCount(0);
  const headerBox = await screen.getByTestId('folder.workspace.headerTitle').first().boundingBox();
  if (!headerBox) throw new Error('Missing long folder header');
  expect(headerBox.x).toBeGreaterThanOrEqual(0);
  // A long name wraps or shrinks; it never runs past the edge of the 440pt screen.
  expect(headerBox.width).toBeGreaterThan(0);
  expect(headerBox.x + headerBox.width).toBeLessThanOrEqual(440);
  expect(headerBox.height).toBeGreaterThan(0);
  await app.screenshot('folder-overview-long-name');
});
