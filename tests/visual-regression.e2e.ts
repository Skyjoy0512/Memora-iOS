import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { join } from 'node:path';
import { focusComposer, launchMemora, requireRootMenu, scrollToControl, tapControl, tapTab } from './ui-helpers';
import { appDataContainer, sql } from './sqlite-fixture-helpers';
import { captureTitled } from './visual-capture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 850) => new Promise<void>(resolve => { setTimeout(resolve, ms); });

async function revealInScrollView(screen: any, control: any, minY = 120, maxY = 560) {
  for (let attempt = 0; attempt < 14; attempt++) {
    if (await control.isVisible()) {
      const box = await control.boundingBox();
      if (box && box.y >= minY && box.y + box.height <= maxY) return;
    }
    await screen.swipe({ from: { x: 187, y: 430 }, to: { x: 187, y: 170 }, duration: 600 });
  }
  await expect(control).toBeVisible();
}

async function openDiagnostics(screen: any) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const diagnostics = screen.getByTestId('settings.category.diagnostics');
  await revealInScrollView(screen, diagnostics);
  await tapControl(diagnostics);
}

async function addScreenReviewSamples(screen: any) {
  await openDiagnostics(screen);
  const add = screen.getByTestId('screenReview.samples.add');
  await revealInScrollView(screen, add);
  await tapControl(add);
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
  await expect(screen.getByRole('button', { name: /^画面確認（サンプル）、/ })).toBeVisible();
}

async function addFolderReviewSamples(screen: any) {
  await openDiagnostics(screen);
  const add = screen.getByTestId('folderReview.samples.add');
  await revealInScrollView(screen, add);
  await tapControl(add);
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
  await expect(screen.getByRole('button', { name: /^事業戦略、/ }).first()).toBeVisible();
}

async function backToLibraryRoot(screen: any) {
  // The native pop transition can expose a stale back control for one read;
  // retry until the Library root's menu is actually visible.
  for (let attempt = 0; attempt < 5; attempt++) {
    const menu = screen.getByLabel('メニュー').first();
    if (await menu.isVisible().catch(() => false)) return;
    const back = screen.getByTestId('BackButton').first();
    if (await back.isVisible().catch(() => false)) {
      await back.tap().catch(() => {});
    }
    await settle(500);
  }
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
}

async function openSidebarDestination(screen: any, name: string) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name, exact: true }).last());
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
}

async function capturePopulatedState(
  app: any,
  device: any,
  screen: any,
  appearance: 'light' | 'dark',
) {
  // Home populated with the deterministic sample records.
  await tapTab(screen, 'ホーム');
  await expect(screen.getByRole('button', { name: /^01 文字起こし前（サンプル）、/ }).first()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-home-${appearance}`);
  await tapTab(screen, 'ライブラリ');

  // Library populated (default two-column folder grid)
  const folderRow = screen.getByRole('button', { name: /^画面確認（サンプル）、/ });
  await expect(folderRow).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-library-populated-${appearance}`);

  // Sidebar in both appearances, including the dark drawer.
  await tapControl(screen.getByLabel('メニュー').first());
  await expect(screen.getByTestId('sidebar.settings')).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-sidebar-${appearance}`);
  await tapControl(screen.getByRole('button', { name: 'メニューを閉じる', exact: true }));
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();

  // Pinned folder shows the pin indicator and moves to the first cell.
  await tapControl(screen.getByLabel('画面確認（サンプル）の操作').first());
  await tapControl(screen.getByRole('button', { name: 'ピン留め', exact: true }));
  await expect(screen.getByRole('button', { name: /^画面確認（サンプル）、.*ピン留め$/ }).first()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-library-pinned-${appearance}`);
  await tapControl(screen.getByLabel('画面確認（サンプル）の操作').first());
  await tapControl(screen.getByRole('button', { name: 'ピン留めを解除', exact: true }));

  // List mode is the same data in a full-width row.
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: 'リスト表示', exact: true }));
  await expect(screen.getByRole('button', { name: /^画面確認（サンプル）(?:、|$)/ })).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-library-list-${appearance}`);
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: 'グリッド表示', exact: true }));

  // Multiple selection keeps the folder on screen with the selection bar.
  await tapControl(screen.getByTestId('library.options'));
  await tapControl(screen.getByRole('button', { name: '選択', exact: true }));
  await tapControl(screen.getByRole('button', { name: /^画面確認（サンプル）、/ }).first());
  await expect(screen.getByText('1件を選択', { exact: true }).first()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-library-selection-${appearance}`);
  await tapControl(screen.getByRole('button', { name: '選択を終了', exact: true }));
  await expect(screen.getByTestId('library.options')).toBeVisible();

  // Folder detail (project detail), followed by its project chat surface.
  await tapControl(screen.getByRole('button', { name: /^画面確認（サンプル）、/ }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-folder-overview-${appearance}`);
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  await expect(screen.getByRole('button', { name: 'ファイル', exact: true, selected: true })).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-folder-detail-${appearance}`);
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-folder-chat-${appearance}`);
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  await expect(screen.getByRole('button', { name: 'ファイル', exact: true, selected: true })).toBeVisible();

  // Record detail: summary, transcript, notes
  const summaryRow = screen.getByRole('button', { name: /^06 要約済み（サンプル）/ });
  await revealInScrollView(screen, summaryRow, 130, 560);
  await tapControl(summaryRow);
  await expect(screen.getByText('06 要約済み（サンプル）', { exact: true }).last()).toBeVisible();
  await expect(screen.getByText(/公開前に録音フローの迷いを減らす/).first()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-meeting-summary-${appearance}`);

  await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }));
  await expect(screen.getByText(/次のリリースでは、録音を始めるまでの迷いをなくす/).first()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-transcript-${appearance}`);

  await tapControl(screen.getByRole('button', { name: 'ノート', exact: true }));
  await expect(screen.getByText(/画面確認用の架空データです。音声ファイルは含みません/).first()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-meeting-notes-${appearance}`);

  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await backToLibraryRoot(screen);
  await expect(screen.getByRole('button', { name: /^画面確認（サンプル）、/ })).toBeVisible();

  // Library search results (keyboard dismissed through onSubmit)
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }).first());
  const query = screen.getByTestId('collection.search.input');
  await expect(query).toBeFocused();
  await query.pressSequentially('サンプル');
  await query.press('Enter');
  await expect.poll(async () => await screen.getByRole('keyboard').isVisible().catch(() => false), { timeout: 5_000 }).toBe(false);
  await expect(screen.getByRole('button', { name: /^01 文字起こし前（サンプル）/ }).first()).toBeVisible();
  await expect(screen.getByText('ファイル、18件', { exact: true })).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-search-results-${appearance}`);
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByTestId('collection.search.input')).not.toBeVisible();

  // Sidebar collections: tasks, documents, people
  await openSidebarDestination(screen, 'タスク');
  await expect(screen.getByTestId('tasks.resting').first()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-tasks-${appearance}`);
  await backToLibraryRoot(screen);

  await openSidebarDestination(screen, '成果物');
  await expect(screen.getByText('画面確認の資料（サンプル）', { exact: true }).last()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-documents-${appearance}`);
  await backToLibraryRoot(screen);

  await openSidebarDestination(screen, '人物');
  await expect(screen.getByText('田中（サンプル）', { exact: true }).last()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-people-${appearance}`);
  await backToLibraryRoot(screen);

  // Marketplace (catalog home)
  await openSidebarDestination(screen, 'マーケットプレイス');
  await expect(screen.getByTestId('marketplace.close')).toBeVisible();
  await settle(1_200);
  await captureTitled(app, screen, `qa-marketplace-${appearance}`);
  await tapControl(screen.getByTestId('marketplace.close'));
  await expect(screen.getByTestId('marketplace.close')).not.toBeVisible();

  // Settings -> profile -> local sign-in sheet
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await tapControl(screen.getByTestId('settings.profile').first());
  const signIn = screen.getByRole('button', { name: 'サインイン、このiPhoneのみ', exact: true });
  await revealInScrollView(screen, signIn, 120, 460);
  await tapControl(signIn);
  await expect(screen.getByTestId('auth.continueLocal')).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-auth-${appearance}`);
  await tapControl(screen.getByTestId('auth.continueLocal'));
  await tapControl(screen.getByTestId('BackButton').first());
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
  await expect(screen.getByTestId('settings.profile').first()).not.toBeVisible();

  // Ask AI saved conversation detail
  await tapTab(screen, 'Ask AI');
  await tapControl(screen.getByRole('button', { name: '履歴', exact: true }));
  await expect(screen.getByText('チャット履歴', { exact: true }).first()).toBeVisible();
  const historyRow = screen.getByRole('button', { name: /^画面確認用の会話（サンプル）/ }).last();
  await tapControl(historyRow);
  await expect(screen.getByText('あなた：画面確認用の会話（サンプル）', { exact: true }).last()).toBeVisible();
  await expect(screen.getByText(/文字起こし前・要約前・処理中・失敗・完了の記録を/).last()).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-ask-history-${appearance}`);
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).first());
  await expect(screen.getByText('チャット履歴', { exact: true })).toHaveCount(0);

  // Capture menu (FAB expanded) and close through the note sheet
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: '追加メニュー', exact: true }).first());
  await expect(screen.getByRole('button', { name: /^録音する(、|$)/ })).toBeVisible();
  await settle();
  await captureTitled(app, screen, `qa-capture-menu-${appearance}`);
  await tapControl(screen.getByRole('button', { name: /^ノートと資料を追加(、|$)/ }));
  await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
}

// Deterministic captures for visual regression comparisons. Empty surfaces
// are captured before samples are added, then the explicit DEBUG review set
// provides stable populated surfaces; fixed sample dates and manifest masks
// remove clock/battery/home-indicator chrome. Dynamic or streaming states are
// covered by interaction E2E instead of pixel baselines.
test('visual regression: empty and populated review surfaces in light and dark', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);

    await tapTab(screen, 'ライブラリ');
    await expect(screen.getByText('ライブラリは空です', { exact: true })).toBeVisible();
    await settle();
    await captureTitled(app, screen, `qa-library-empty-${appearance}`);

    await tapTab(screen, 'Ask AI');
    await expect(screen.getByTestId('ai.agentSuggestions')).toBeVisible();
    await expect(screen.getByTestId(/^ai\.suggestion\./)).toHaveCount(3);
    await settle();
    await captureTitled(app, screen, `qa-ask-empty-${appearance}`);

    await tapControl(screen, screen.getByLabel('メニュー').first());
    await tapControl(screen, screen.getByTestId('sidebar.settings'));
    await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
    await settle();
    await captureTitled(app, screen, `qa-settings-root-${appearance}`);
    await tapControl(screen, screen.getByRole('button', { name: '閉じる', exact: true }));
    await expect(screen.getByTestId('settings.profile').first()).not.toBeVisible();
  }

  await device.setAppearance('light');
  await addScreenReviewSamples(screen);
  await expect(screen.getByTestId('root.tab.files')).toBeSelected();
  await capturePopulatedState(app, device, screen, 'light');

  await device.setAppearance('dark');
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await capturePopulatedState(app, device, screen, 'dark');

  // DEBUG-only dense folder review set: multiple folders, pinned and
  // long-name cards and list wrapping. These run after the single-sample
  // surfaces so existing baselines keep their scope.
  await device.setAppearance('light');
  await addFolderReviewSamples(screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await expect(screen.getByRole('button', { name: /^事業戦略、/ }).first()).toBeVisible();
    await settle();
    await captureTitled(app, screen, `qa-library-review-grid-${appearance}`);

    await tapControl(screen.getByTestId('library.options'));
    await tapControl(screen.getByRole('button', { name: 'リスト表示', exact: true }));
    await expect(screen.getByRole('button', { name: /^2026年度下期事業戦略および中期経営計画(?:、|$)/ }).first()).toBeVisible();
    await settle();
    await captureTitled(app, screen, `qa-library-review-list-${appearance}`);
    await tapControl(screen.getByTestId('library.options'));
    await tapControl(screen.getByRole('button', { name: 'グリッド表示', exact: true }));
    await expect(screen.getByRole('button', { name: /^事業戦略、/ }).first()).toBeVisible();
  }

  // Settled collapsed footer in both appearances, captured after the review
  // surfaces so their existing scroll positions and baselines stay unchanged.
  await device.setAppearance('light');
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ライブラリ');
  await expect(screen.getByRole('button', { name: /^事業戦略、/ }).first()).toBeVisible();
  const homeTabRole = screen.getByRole('tab', { name: 'ホーム', exact: true });
  // Scroll to the bottom clamp so the captured offset does not depend on
  // deceleration timing; the settled footer is collapsed there.
  for (let index = 0; index < 4; index++) {
    await screen.swipe({ from: { x: 187, y: 470 }, to: { x: 187, y: 180 }, duration: 600 });
    await new Promise<void>(resolve => { setTimeout(resolve, 350); });
  }
  await new Promise<void>(resolve => { setTimeout(resolve, 1000); });
  await expect(homeTabRole).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '追加メニュー', exact: true })).toHaveCount(0);
  await settle();
  await captureTitled(app, screen, 'qa-scroll-collapsed-light');
  await device.setAppearance('dark');
  await settle();
  await expect(homeTabRole).toHaveCount(0);
  await expect(screen.getByRole('button', { name: '追加メニュー', exact: true })).toHaveCount(0);
  await captureTitled(app, screen, 'qa-scroll-collapsed-dark');
});


test('visual regression: folder colours on covers and the colour picker', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapTab(screen, 'ライブラリ');
  await addFolderReviewSamples(screen);

  const covers: [string, string][] = [
    ['tsuchi', '事業戦略'],
    ['sora', 'プロダクト開発'],
    ['ha', '営業定例会'],
    ['wakaba', '新規事業企画'],
    ['ai', 'デザインレビュー'],
    ['nendo', 'マーケティング'],
    ['sakura', '採用面談'],
  ];
  const optionsBox = await screen.getByTestId('library.options').first().boundingBox();
  const centerX = Math.round(((optionsBox?.x ?? 355) + (optionsBox?.width ?? 32) + 16) / 2);
  const openFolder = async (name: string) => {
    const escaped = name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    for (let attempt = 0; attempt < 4; attempt++) {
      // Enough travel to reach the top of the 18-folder sample grid on 440 pt.
      for (let i = 0; i < 16; i++) {
        await screen.swipe({ from: { x: centerX, y: 250 }, to: { x: centerX, y: 430 }, duration: 280 });
      }
      await settle(300);
      for (let step = 0; step < 24; step++) {
        const row = screen.getByRole('button', { name: new RegExp('^' + escaped + '、') }).first();
        if (await row.isVisible().catch(() => false)) {
          const box = await row.boundingBox().catch(() => null);
          if (box && box.y >= 120 && box.y + box.height <= 600) {
            await tapControl(row);
            try {
              await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible({ timeout: 3_500 });
              return;
            } catch {
              const back = screen.getByTestId('BackButton').first();
              if (await back.isVisible().catch(() => false)) await tapControl(back);
              await settle(300);
              break;
            }
          }
        }
        await screen.swipe({ from: { x: centerX, y: 520 }, to: { x: centerX, y: 360 }, duration: 320 });
        await settle(180);
      }
    }
    await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  };
  for (const [tone, name] of covers) {
    await openFolder(name);
    await expect(screen.getByTestId('folder.workspace.headerTitle').first()).toBeVisible();
    await settle();
    await captureBothSurfaces(app, device, screen, `qa-tone-cover-${tone}`);
    await backToLibraryRoot(screen);
    await settle(350);
  }

  await openFolder('プロダクト開発');
  await tapControl(screen.getByLabel('その他').last());
  await tapControl(screen.getByRole('button', { name: '色と図柄を変更', exact: true }));
  await expect(screen.getByText('色と図柄', { exact: true }).first()).toBeVisible();
  await settle();
  await captureBothSurfaces(app, device, screen, 'qa-folder-tone-picker');
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
});

async function captureBothSurfaces(app: any, device: any, screen: any, name: string) {
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(650);
    await captureTitled(app, screen, `${name}-${appearance}`);
  }
  await device.setAppearance('light');
}

async function openSettingsCategory(screen: any, id: string) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  const row = screen.getByTestId(`settings.category.${id}`).first();
  await scrollToControl(screen, row, { minimumY: 100, maximumY: 560 });
  await tapControl(row);
}

function reportSeedJSON() {
  const ref = (iso: string) => Date.parse(iso) / 1000 - 978307200;
  const activeSourceID = 'a8e50000-0000-4000-8000-00000000b011';
  const active = {
    id: 'a8e50000-0000-4000-8000-00000000b001',
    query: '箱根の日帰り温泉と交通アクセス',
    mode: 'deepResearch',
    queries: ['箱根 日帰り温泉 公式 アクセス', '箱根 日帰り温泉 料金 営業時間', '箱根 周辺 交通 渋滞 駐車場'],
    sources: [
      {
        id: 'a8e50000-0000-4000-8000-00000000b111', title: '箱根の日帰り温泉｜公式案内',
        url: 'https://onsen.example.jp/hakone/daytrip',
        text: '箱根湯本・強羅・仙石原の日帰り温泉と営業時間を案内。',
        kind: 'extractedPassage', retrievedAt: ref('2026-11-20T10:06:00+09:00'),
      },
      {
        id: 'a8e50000-0000-4000-8000-00000000b112', title: '箱根 周辺の交通アクセス比較',
        url: 'https://travel.example.com/hakone-access',
        text: '新宿から箱根湯本までの電車・高速バスの所要時間を比較。',
        kind: 'searchExcerpt', retrievedAt: ref('2026-11-20T10:06:30+09:00'),
      },
      {
        id: 'a8e50000-0000-4000-8000-00000000b113', title: '箱根の駐車場と渋滞情報',
        url: 'https://drive.example.jp/hakone-parking',
        text: '週末の混雑時間帯と主要観光地の駐車場をまとめた案内。',
        kind: 'searchExcerpt', retrievedAt: ref('2026-11-20T10:07:00+09:00'),
      },
    ],
    completedQueries: ['箱根 日帰り温泉 公式 アクセス'],
    answer: '',
    citedSourceIDs: [],
    savedSourceIDs: [],
    status: 'searching',
    createdAt: ref('2026-11-20T10:05:00+09:00'),
    progressEvents: ['手順: 全体像と基本の情報', '手順: くわしい中身と例', '手順: 進め方と日程',
      '検索を開始: 箱根 日帰り温泉 公式 アクセス', '検索完了: 箱根 日帰り温泉 公式 アクセス → 3件'],
    engineLabel: 'Brave Search',
    modelLabel: 'DeepSeek',
    modelCalls: 1,
  };
  const sourceIDs = [
    'a8e50000-0000-4000-8000-00000000b101',
    'a8e50000-0000-4000-8000-00000000b102',
    'a8e50000-0000-4000-8000-00000000b103',
  ];
  const completed = {
    id: 'a8e50000-0000-4000-8000-00000000b002',
    query: '京都の会議向けホテルを比べる',
    mode: 'deepResearch',
    queries: ['京都 会議 ホテル 会議室 公式', '京都 駅近 ホテル 会議室 料金', '京都 ホテル 会議 実績 口コミ'],
    sources: [
      {
        id: sourceIDs[0], title: '京都駅周辺の会議室を備えるホテル｜公式',
        url: 'https://hotel.example.jp/kyoto/meeting',
        text: '京都駅から徒歩5分。最大80名の会議室とプロジェクターを備える。',
        kind: 'extractedPassage', retrievedAt: ref('2026-11-20T11:20:00+09:00'),
      },
      {
        id: sourceIDs[1], title: '京都 会議 ホテル 比較ガイド',
        url: 'https://travel.example.com/kyoto-meeting-hotels',
        text: '駅近ホテル3件を比較。1泊あたりの目安と会議室の収容人数を掲載。',
        kind: 'searchExcerpt', retrievedAt: ref('2026-11-20T11:21:00+09:00'),
      },
      {
        id: sourceIDs[2], title: '京都市の観光統計（参考）',
        url: 'https://www.city.kyoto.lg.jp/kanko/toukei',
        text: '2025年の宿泊客数と外国人旅行者数の推移。',
        kind: 'searchExcerpt', retrievedAt: ref('2026-11-20T11:22:00+09:00'),
      },
    ],
    completedQueries: ['京都 会議 ホテル 会議室 公式', '京都 駅近 ホテル 会議室 料金', '京都 ホテル 会議 実績 口コミ'],
    answer: '## 結論\n\n京都駅から徒歩圏で会議室を備えるホテルは3件に絞れました。【Web1】【Web2】\n\n- 会議室の収容人数と料金は、予約日と利用時間で変わります。\n- 公式サイトで空き状況とプロジェクター設備を確認してください。\n\n## 確認したいこと\n\n- 参加人数と開始時刻が決まれば、候補を2件に絞れます。',
    citedSourceIDs: sourceIDs,
    sentSourceIDs: sourceIDs,
    savedSourceIDs: [],
    status: 'complete',
    createdAt: ref('2026-11-20T11:30:00+09:00'),
    progressEvents: ['手順: 全体像と基本の情報', '手順: くわしい中身と例', '手順: 進め方と日程'],
    coverageGaps: ['公開・更新日時が未確認の資料がある', '一次資料の候補が未確認'],
    engineLabel: 'Brave Search',
    modelLabel: 'DeepSeek',
    modelCalls: 1,
  };
  return JSON.stringify([active, completed]);
}


function journalFixtureJSON() {
  const ref = (iso: string) => Date.parse(iso) / 1000 - 978307200;
  const entries = [
    {
      id: 'a8e50000-0000-4000-8000-00000000c101',
      createdAt: ref('2026-11-20T08:30:00+09:00'),
      title: '朝の散歩メモ', summary: '朝の風が気持ちよく、公園を20分歩いた。',
      source: 'iphone', kind: 'memo', origin: 'manual',
    },
    {
      id: 'a8e50000-0000-4000-8000-00000000c102',
      createdAt: ref('2026-11-20T12:30:00+09:00'),
      title: 'ランチの相談', summary: '新しい定食屋の話で盛り上がった。',
      source: 'iphone', kind: 'memo', origin: 'manual',
    },
  ];
  const tasks = [
    {
      id: 'a8e50000-0000-4000-8000-00000000c201',
      title: '議事録の共有を確認する', isCompleted: true,
      completedAt: ref('2026-11-20T16:00:00+09:00'), ownedByMe: true,
    },
  ];
  return { entries, tasks };
}

test('visual regression: journal, work, research and settings references', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen, { calendar: 'deny' });
  const monthButton = () => screen.getByRole('button', { name: '月', exact: true }).first();
  const weekButton = () => screen.getByRole('button', { name: '週', exact: true }).first();
  const dayButton = () => screen.getByRole('button', { name: '日', exact: true }).first();

  // Calendar connection guide from a Home that already has a record (the
  // first-run guide keeps the calendar prompt out of the empty Home).
  const homeIdentity = await device.foregroundApp();
  await device.closeApp();
  await device.openApp(homeIdentity.bundleId!, {
    relaunch: true,
    launchArguments: ['-memora.home.hasEverHadRecord', 'YES'],
  });
  await requireRootMenu(app, screen);
  await expect(screen.getByRole('button', { name: /^予定から、すぐ録音/ })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: /^予定から、すぐ録音/ }));
  await expect(screen.getByText('予定と議事録を、ひとつに', { exact: true })).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-calendar-connection');
  await tapControl(screen.getByRole('button', { name: 'あとで', exact: true }).last());

  // Deterministic journal samples on the fixed reference date, plus two
  // non-sample notes and a completed task so week and recap have content.
  const identity = await device.foregroundApp();
  const bundleId = identity.bundleId!;
  await device.closeApp();
  const database = join(appDataContainer(bundleId), 'Library', 'Application Support', 'Memora', 'memora.sqlite');
  const journalFixture = journalFixtureJSON();
  const entryHex = Buffer.from(JSON.stringify(journalFixture.entries)).toString('hex');
  const taskHex = Buffer.from(JSON.stringify(journalFixture.tasks)).toString('hex');
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memoraLifeLogEntries',X'${entryHex}',0), ('memoraTasks',X'${taskHex}',0);`);
  await device.openApp(bundleId, { relaunch: true, launchArguments: ['-MEMORA_UI_PREVIEW', 'journal-samples'] });
  await expect(screen.getByTestId('root.tab.journal')).toBeSelected();
  await expect(screen.getByText('製品会議', { exact: true }).first()).toBeVisible({ timeout: 30_000 });
  await captureBothSurfaces(app, device, screen, 'qa-journal-day');

  await tapControl(weekButton());
  await expect(screen.getByText('この週のこと', { exact: true })).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-journal-week');

  await tapControl(monthButton());
  await expect(screen.getByText('11月', { exact: true }).first()).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-journal-month');

  await tapControl(dayButton());
  await expect(screen.getByText('製品会議', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'ふりかえりを開く', exact: true }));
  await expect(screen.getByText('11月20日(金)', { exact: true })).toBeVisible();
  await expect(screen.getByText('「朝の散歩メモ」を書き残しました。「ランチの相談」も残しました。', { exact: true }).last())
    .toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-journal-recap');
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).last());

  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'ジャーナルに残すもの', exact: true }));
  await expect(screen.getByText('ジャーナルに残すもの', { exact: true }).last()).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-journal-settings');
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).last());

  // Seed deterministic research reports while the app is closed.
  await device.closeApp();
  const reportHex = Buffer.from(reportSeedJSON()).toString('hex');
  sql(database, `INSERT OR REPLACE INTO documents(key,data,updated_at) VALUES ('memora.webResearch.v1',X'${reportHex}',0);`);
  await device.openApp(bundleId, { relaunch: true, launchArguments: ['-MEMORA_UI_PREVIEW', 'calendar-event'] });
  await expect(screen.getByRole('button', { name: /^memoraアプリ開発定例会/ }).first()).toBeVisible({ timeout: 30_000 });
  await captureBothSurfaces(app, device, screen, 'qa-home-calendar-connected');

  // Connected settings screens.
  await openSettingsCategory(screen, 'integrations');
  await expect(screen.getByText('Gmail', { exact: true }).first()).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-integrations');
  await tapControl(screen.getByTestId('BackButton').first());
  const aiRow = screen.getByTestId('settings.category.aiModel').first();
  await scrollToControl(screen, aiRow, { minimumY: 100, maximumY: 560 });
  await expect(aiRow).toBeVisible();
  await tapControl(aiRow);
  await expect(screen.getByTestId('settings.ai.engine')).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-ai-settings');
  await tapControl(screen.getByTestId('BackButton').first());
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());

  // Ask AI Work and stored research states.
  await device.closeApp();
  await device.openApp(bundleId, { relaunch: true, launchArguments: ['-MEMORA_UI_PREVIEW', 'askai-work'] });
  const activeCard = screen.getByRole('button', { name: /^箱根の日帰り温泉と交通アクセス/ }).first();
  await expect(activeCard).toBeVisible({ timeout: 30_000 });
  await expect(screen.getByText(/^3件を読みました/).last()).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-ask-work');
  await tapControl(activeCard);
  await expect(screen.getByText('箱根の日帰り温泉と交通アクセス', { exact: true }).last()).toBeVisible();
  await expect(screen.getByText(/^3件を読みました/).last()).toBeVisible();
  await expect(screen.getByLabel('全体像と基本の情報、3件から', { exact: true }).last()).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-research-progress');
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).last());

  await tapControl(screen.getByRole('button', { name: '終わったワーク', exact: true }));
  const finished = screen.getByRole('button', { name: /^京都の会議向けホテルを比べる/ }).first();
  await expect(finished).toBeVisible();
  await tapControl(finished);
  await expect(screen.getByText('調べたこと', { exact: true })).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-research-completed');
  // The source card has one rotating disclosure arrow; opening reveals the
  // stored excerpt and its open-page action, closing hides them again.
  await screen.swipe({ from: { x: 200, y: 580 }, to: { x: 200, y: 340 }, duration: 500 });
  const completedSource = screen.getByLabel(/^1、京都駅周辺の会議室を備えるホテル｜公式/).first();
  await tapControl(completedSource);
  await expect(screen.getByRole('button', { name: '元のページを開く', exact: true })).toBeVisible();
  await tapControl(completedSource);
  await expect(screen.getByRole('button', { name: '元のページを開く', exact: true })).not.toBeVisible();
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).last());

  // Person detail and face picker from the sample person.
  await openSidebarDestination(screen, '人物');
  const personRow = screen.getByRole('button', { name: /^田中（サンプル）/ }).first();
  await expect(personRow).toBeVisible();
  await tapControl(personRow);
  const faceButton = screen.getByRole('button', { name: '田中（サンプル）の顔を選ぶ', exact: true });
  await expect(faceButton).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-person-detail');
  await tapControl(faceButton);
  await expect(screen.getByText('顔を選ぶ', { exact: true })).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-face-picker');
});

test('visual regression: settings AI and services references', { timeout: 600_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSettingsCategory(screen, 'aiModel');
  await expect(screen.getByTestId('settings.ai.engine')).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-settings-ai');

  await tapControl(screen.getByTestId('BackButton').first());
  const integrations = screen.getByTestId('settings.category.integrations').first();
  await scrollToControl(screen, integrations, { minimumY: 100, maximumY: 560 });
  await tapControl(screen, integrations);
  await expect(screen.getByText('つなげるもの', { exact: true })).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-settings-services');
});

test('visual regression: AI model sheet with registered models', { timeout: 600_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  const identity = await device.foregroundApp();
  await device.closeApp();
  await device.openApp(identity.bundleId!, {
    relaunch: true,
    launchArguments: ['-MEMORA_UI_PREVIEW', 'ai-model-fixture'],
  });
  await expect(screen.getByTestId('root.tab.askAI')).toBeVisible({ timeout: 20_000 });
  await tapTab(screen, 'Ask AI');
  await focusComposer(screen);
  await tapControl(screen.getByTestId('ai.composer.model'));
  await expect(screen.getByText('モデルを選択', { exact: true }).first()).toBeVisible();
  for (const name of ['自動', 'GPT-5', 'Claude Sonnet 4', 'Gemini 2.5 Pro']) {
    await expect(screen.getByText(name, { exact: true }).first()).toBeVisible();
  }
  await expect(screen.getByRole('button', { name: /^GPT-5、OpenAI/ })).toBeEnabled();
  await expect(screen.getByRole('button', { name: /^Claude Sonnet 4、Claude/ })).toBeEnabled();
  await expect(screen.getByRole('button', { name: /^Gemini 2.5 Pro、/ })).toBeDisabled();
  await captureBothSurfaces(app, device, screen, 'qa-ai-model-sheet');
});

test('visual regression: attachment, summary, speaker, task and folder sheets', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await addScreenReviewSamples(screen);

  // Ask AI attachment sheet.
  await tapTab(screen, 'Ask AI');
  await tapControl(screen.getByTestId('ai.composer.add'));
  await expect(screen.getByRole('button', { name: 'カメラ', exact: true })).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-attachment-sheet');
  // Tap the dimmed area above the sheet; a drag that starts on a card can be
  // swallowed by the card button on the shorter 375 pt sheet.
  await screen.tapAt({ x: 200, y: 60 });
  await expect(screen.getByTestId('ai.composer.add')).toBeVisible();

  // Folder settings from the sample folder's workspace menu.
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: /^画面確認（サンプル）、/ }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByRole('button', { name: 'フォルダの設定', exact: true }));
  await expect(screen.getByText('フォルダの設定', { exact: true }).first()).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-folder-settings');
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();

  // Summary settings and speaker edit from the ready sample record.
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }).first());
  const summaryRow = screen.getByRole('button', { name: /^06 要約済み（サンプル）/ }).first();
  await revealInScrollView(screen, summaryRow, 130, 560);
  await tapControl(screen, summaryRow);
  await expect(screen.getByText('記録', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }));
  await tapControl(screen.getByTestId('meeting.summary.regenerate'));
  await expect(screen.getByText('要約する', { exact: true }).first()).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-summary-settings');
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }).last());

  await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }).first());
  const speaker = screen.getByRole('button', { name: '田中', exact: true }).first();
  await scrollToControl(screen, speaker, { minimumY: 100, maximumY: 560 });
  await tapControl(speaker);
  await expect(screen.getByText('話者を直す', { exact: true }).first()).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-speaker-edit');
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }).last());
  await expect(screen.getByText('記録', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByTestId('BackButton').first());
  await expect(screen.getByTestId('library.options')).toBeVisible();

  // Task edit from the sample task list. The old sample now waits in resting
  // tasks, so return it to the list the same way a person would.
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name: 'タスク', exact: true }).last());
  await tapControl(screen.getByTestId('tasks.resting').first());
  const sampleTaskTitle = 'サンプル：文字起こしと要約の画面を確認する';
  await tapControl(screen.getByRole('button', { name: `${sampleTaskTitle}は、まだやる`, exact: true }));
  await expect(screen.getByRole('button', { name: `${sampleTaskTitle}は、まだやる`, exact: true })).toHaveCount(0, { timeout: 5_000 });
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  const task = screen.getByRole('button', { name: /^サンプル：文字起こしと要約の画面を確認する、/ }).first();
  await expect(task).toBeVisible();
  await tapControl(screen, task);
  await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible();
  await captureBothSurfaces(app, device, screen, 'qa-task-edit');
});
