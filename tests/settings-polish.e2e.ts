import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, scrollToControl, tapControl } from './ui-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

async function openSettings(screen: any) {
  await tapControl(screen, screen.getByLabel('メニュー'));
  await tapControl(screen, screen.getByRole('button', { name: '設定', exact: true }).last());
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
}

async function category(screen: any, id: string) {
  // Returning from a category keeps the root list's scroll position.
  for (let i = 0; i < 4 && !(await screen.getByTestId('settings.profile').first().isVisible()); i++) {
    await screen.swipe({ from: { x: 215, y: 300 }, to: { x: 215, y: 730 }, duration: 500 });
  }
  const row = screen.getByTestId(`settings.category.${id}`).first();
  await scrollToControl(screen, row);
  await tapControl(screen, row);
}

async function back(screen: any) {
  await tapControl(screen, screen.getByTestId('BackButton').first());
}

async function revealSettingRow(screen: any, row: any) {
  for (let attempt = 0; attempt < 24; attempt++) {
    const box = await row.boundingBox().catch(() => null);
    if (box && box.height >= 43.5 && box.y >= 100 && box.y <= 900) return box;
    // Form exposes off-screen rows with a clipped frame, so nudge in the
    // direction that reveals the row until its full height is measurable.
    if (box && box.y < 100) {
      await screen.swipe({ from: { x: 215, y: 300 }, to: { x: 215, y: 460 }, duration: 500 });
    } else {
      await screen.swipe({ from: { x: 215, y: 760 }, to: { x: 215, y: 600 }, duration: 500 });
    }
  }
  return await row.boundingBox();
}

test('settings polish: topic hierarchy, profile editing and shared sidebar icons', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await tapControl(screen, screen.getByLabel('メニュー'));
    await expect(screen.getByLabel('ワークスペース', { exact: true })).not.toBeVisible();
    await app.screenshot(`sidebar-top-${appearance}`);
    // The drawer keeps the app's destinations and its settings entry; projects
    // live in the Library, and the recorder lives under Settings › 録音.
    for (const name of ['マーケットプレイス', 'タスク', '成果物', '人物']) {
      await expect(screen.getByRole('button', { name, exact: true }).first()).toBeVisible();
    }
    await expect(screen.getByTestId('sidebar.settings')).toBeVisible();
    await app.screenshot(`sidebar-${appearance}`);
    await tapControl(screen, screen.getByRole('button', { name: '設定', exact: true }).last());
    await expect(screen.getByRole('switch')).not.toBeVisible();
    await expect(screen.getByText('Gmail', { exact: true })).not.toBeVisible();
    await expect(screen.getByText('AIモデル', { exact: true })).not.toBeVisible();
    await app.screenshot(`settings-topics-${appearance}`);
    for (const id of ['transcription', 'notifications', 'voice', 'recorderDevice', 'aiModel', 'summaryStyle', 'askAIMemory', 'integrations', 'workspace', 'appearance', 'privacy', 'data', 'recentlyDeleted', 'about', 'diagnostics']) {
      const row = screen.getByTestId(`settings.category.${id}`).first();
      const box = await revealSettingRow(screen, row);
      expect(box?.height).toBeGreaterThanOrEqual(43.5);
    }
    await app.screenshot(`settings-topics-bottom-${appearance}`);
    await tapControl(screen, screen.getByRole('button', { name: '閉じる', exact: true }));
  }
  await device.setAppearance('light');
  await openSettings(screen);
  await tapControl(screen, screen.getByTestId('settings.profile').first());
  await expect(screen.getByPlaceholder('表示する名前')).toBeVisible();
  await expect(screen.getByRole('button', { name: 'ミー文字・絵文字を選ぶ', exact: true }).first()).toBeVisible();
});

test('settings polish: personal workspace stays selectable and unavailable team setup is explained', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen, screen.getByLabel('メニュー'));
  await expect(screen.getByTestId('sidebar.search')).toBeVisible();
  await expect(screen.getByLabel('ワークスペース', { exact: true })).not.toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '設定', exact: true }).last());
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
  await category(screen, 'workspace');
  const workspace = screen.getByTestId('workspace.option.personal');
  await expect(workspace).toBeVisible();
  await expect(workspace).toBeSelected();
  await tapControl(screen, workspace);
  await expect(workspace).toBeSelected();
  await expect(screen.getByText('チーム', { exact: true })).toBeVisible();
  await expect(screen.getByRole('button', { name: 'チームを作る', exact: true })).toBeDisabled();
  await expect(screen.getByRole('button', { name: '招待コードで参加する', exact: true })).toBeDisabled();
  await app.screenshot('workspace-team-unavailable');
});

test('settings polish: demo replacement needs explicit destructive confirmation', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSettings(screen);
  await category(screen, 'diagnostics');
  const replace = screen.getByRole('button', { name: 'デモデータに置き換える', exact: true });
  await scrollToControl(screen, replace);
  await tapControl(replace);
  await expect(screen.getByText('既存の内容をデモデータに置き換えますか？', { exact: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }));
  await expect(replace).toBeVisible();
});

test('settings polish: appearance preferences survive restart without changing records', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSettings(screen);
  await category(screen, 'appearance');
  const auto = screen.getByRole('button', { name: '自動', exact: true });
  const dark = screen.getByRole('button', { name: 'ダーク', exact: true });
  const light = screen.getByRole('button', { name: 'ライト', exact: true });
  const haptics = screen.getByRole('switch', { name: /さわった時に震える/ }).first();
  await expect(auto).toBeSelected();
  await expect(haptics).toBeChecked();
  await tapControl(dark);
  await expect(dark).toBeSelected();
  await expect(light).not.toBeSelected();
  await tapControl(haptics);
  await expect(haptics).not.toBeChecked();
  await app.screenshot('appearance-preferences-dark');
  await app.restart();
  await openSettings(screen);
  await category(screen, 'appearance');
  await expect(screen.getByRole('button', { name: 'ダーク', exact: true })).toBeSelected();
  await expect(screen.getByRole('switch', { name: /さわった時に震える/ }).first()).not.toBeChecked();
  await tapControl(screen.getByRole('button', { name: '自動', exact: true }));
  await expect(screen.getByRole('button', { name: '自動', exact: true })).toBeSelected();
  await tapControl(screen.getByRole('switch', { name: /さわった時に震える/ }).first());
  await expect(screen.getByRole('switch', { name: /さわった時に震える/ }).first()).toBeChecked();
});

test('settings polish: relocated AI, recording, plan and connection controls remain reachable', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSettings(screen);

  // Profile owns the account and plan controls.
  await tapControl(screen, screen.getByTestId('settings.profile').first());
  await expect(screen.getByPlaceholder('表示する名前')).toBeVisible();
  const plan = screen.getByRole('button', { name: /^プラン、/ });
  await scrollToControl(screen, plan);
  await tapControl(plan);
  await expect(screen.getByText(/購入・復元は準備中/)).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).last());
  for (const name of ['AIクレジット', '法人ライセンス']) {
    const row = screen.getByText(name, { exact: true });
    await scrollToControl(screen, row);
    await expect(row).toBeVisible();
  }
  await back(screen);

  await category(screen, 'transcription');
  await expect(screen.getByText('話す言葉', { exact: true })).toBeVisible();
  await expect(screen.getByText('用語集', { exact: true })).toBeVisible();
  await app.screenshot('recording-transcription');
  await back(screen);

  await category(screen, 'voice');
  await expect(screen.getByText('自分の声', { exact: true })).toBeVisible();
  await expect(screen.getByRole('switch', { name: '録音のあとに声ごとに分ける', exact: true })).toBeVisible();
  await app.screenshot('recording-voice');
  await back(screen);

  await category(screen, 'recorderDevice');
  await expect(screen.getByTestId('recorder.omi')).toBeVisible();
  await expect(screen.getByText('音声ファイルを取り込む', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('recorder.otherApps')).toBeVisible();
  await app.screenshot('recording-device');
  await back(screen);

  await category(screen, 'aiModel');
  await expect(screen.getByTestId('settings.ai.engine')).toBeVisible();
  await expect(screen.getByText('自分のAIサービス', { exact: true })).toBeVisible();
  const effectiveAI = screen.getByText('いま使うAI', { exact: true });
  await scrollToControl(screen, effectiveAI);
  await expect(effectiveAI).toBeVisible();
  await app.screenshot('ai-model');
  await back(screen);

  await category(screen, 'summaryStyle');
  await expect(screen.getByText('テンプレート', { exact: true })).toBeVisible();
  await expect(screen.getByText('仕事・活動', { exact: true })).toBeVisible();
  const processingStatus = screen.getByText('処理の状況', { exact: true });
  await scrollToControl(screen, processingStatus);
  await expect(processingStatus).toBeVisible();
  await app.screenshot('ai-summary-style');
  await back(screen);

  await category(screen, 'askAIMemory');
  await expect(screen.getByText('記憶を使う', { exact: true })).toBeVisible();
  await expect(screen.getByText('スキル', { exact: true })).toBeVisible();
  await expect(screen.getByText('決まった時間の依頼', { exact: true })).not.toBeVisible();
  await expect(screen.getByTestId('settings.memory.addResident')).toHaveCount(0);
  await app.screenshot('ai-memory-skills');
  await back(screen);

  await category(screen, 'integrations');
  await expect(screen.getByText('Gmail', { exact: true })).toBeVisible();
  await expect(screen.getByText('スキル', { exact: true })).not.toBeVisible();
  await app.screenshot('integrations-topic');
  await tapControl(screen, screen.getByText('Gmail', { exact: true }));
  await expect(screen.getByText('まだつながっていません', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('connector.requirement')).toBeVisible();
  const connect = screen.getByRole('button', { name: 'Gmailにつなぐ', exact: true });
  await scrollToControl(screen, connect);
  await tapControl(screen, connect);
  const gmailConnect = screen.getByRole('button', { name: 'Gmailと連携', exact: true });
  await expect(gmailConnect).toBeVisible();
  await expect(gmailConnect).toBeDisabled();
  await expect(screen.getByText(/接続設定がまだ入っていません/).first()).toBeVisible();
  await back(screen);
  await back(screen);
  await tapControl(screen, screen.getByText('Google Drive', { exact: true }));
  await expect(screen.getByText('このサービスとの連携は準備中です。')).toBeVisible();
});

test('settings polish: privacy, licenses and empty journal row stay honest', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSettings(screen);
  await category(screen, 'privacy');
  await expect(screen.getByRole('switch', { name: 'Face IDでロック', exact: true })).toBeVisible();
  await expect(screen.getByText('記録の置き場所', { exact: true })).toBeVisible();
  await back(screen);
  await category(screen, 'data');
  await expect(screen.getByText('使っている容量', { exact: true })).toBeVisible();
  await expect(screen.getByText('最後のバックアップ', { exact: true })).toBeVisible();
  await expect(screen.getByText('保管された記録', { exact: true })).toHaveCount(0);
  await back(screen);
  await category(screen, 'recentlyDeleted');
  await expect(screen.getByText('最近削除した項目はありません', { exact: true })).toBeVisible();
  await back(screen);
  await category(screen, 'about');
  await expect(screen.getByText('ヘルプ', { exact: true })).toBeVisible();
  await expect(screen.getByText('利用規約', { exact: true })).toBeVisible();
  await expect(screen.getByText('プライバシーポリシー', { exact: true })).toBeVisible();
  await expect(screen.getByText('使っている部品とライセンス', { exact: true })).toBeVisible();
  await expect(screen.getByText('データの保存先と外部送信', { exact: true })).toHaveCount(0);
  await tapControl(screen, screen.getByText('ヘルプ', { exact: true }));
  for (const question of ['録音するには', '文字起こしがうまくいかない時', '記録をなくさないために', 'iPhoneの外に送るもの', 'ロック']) {
    await expect(screen.getByRole('button', { name: question, exact: true })).toBeVisible();
  }
  await tapControl(screen.getByRole('button', { name: 'iPhoneの外に送るもの', exact: true }));
  await expect(screen.getByText(/ロックと外部送信.*クラウドAI/)).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ロックと外部送信を開く', exact: true }));
  await expect(screen.getByText('iPhoneの外へ送るもの', { exact: true })).toBeVisible();
  await back(screen);
  await back(screen);
  const licenses = screen.getByText('使っている部品とライセンス', { exact: true });
  await scrollToControl(screen, licenses);
  await tapControl(screen, licenses);
  await expect(screen.getByTestId('settings.openSourceLicenses')).toBeVisible();
});

test('settings polish: four overview tiles share row heights and notifications report the task deadline count', { timeout: 180_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSettings(screen);
  const tileIds = ['transcription', 'aiModel', 'notifications', 'data'];
  const boxes: any[] = [];
  for (const id of tileIds) {
    const tile = screen.getByTestId(`settings.category.${id}`).first();
    await expect(tile).toBeVisible();
    const box = await tile.boundingBox();
    if (!box) throw new Error(`Missing tile ${id}`);
    boxes.push(box);
  }
  // Two equal-height tiles per ordinary-width row.
  expect(Math.abs(boxes[0].height - boxes[1].height)).toBeLessThanOrEqual(1);
  expect(Math.abs(boxes[2].height - boxes[3].height)).toBeLessThanOrEqual(1);
  expect(Math.abs(boxes[0].y - boxes[1].y)).toBeLessThanOrEqual(1);
  expect(Math.abs(boxes[2].y - boxes[3].y)).toBeLessThanOrEqual(1);
  expect(boxes[0].y).toBeLessThan(boxes[2].y);

  for (const heading of ['録音と要約', 'AIとつながり', 'このiPhone', 'サポート']) {
    const label = screen.getByText(heading, { exact: true }).first();
    await scrollToControl(screen, label, { minimumY: 100, maximumY: 760 });
    await expect(label).toBeVisible();
  }
  for (let i = 0; i < 5; i++) {
    if (await screen.getByTestId('settings.category.notifications').first().isVisible().catch(() => false)) break;
    await screen.swipe({ from: { x: 215, y: 260 }, to: { x: 215, y: 700 }, duration: 450 });
  }
  await tapControl(screen.getByTestId('settings.category.notifications').first());
  await expect(screen.getByText('タスクの期限', { exact: true })).toBeVisible();
  await expect(screen.getByText(/^タスクの期限、.*0件$/).first()).toBeVisible();
});
