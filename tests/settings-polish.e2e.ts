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

test('settings polish: topic hierarchy, profile editing and shared sidebar icons', { timeout: 240_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await tapControl(screen, screen.getByLabel('メニュー'));
    await expect(screen.getByLabel('ワークスペース', { exact: true })).not.toBeVisible();
    await app.screenshot(`sidebar-top-${appearance}`);
    // The drawer keeps the app's destinations and its settings entry; projects
    // live in the Library, and the recorder lives under Settings › 録音.
    for (const name of ['マーケットプレイス', 'タスク', '資料', '人物']) {
      await expect(screen.getByRole('button', { name, exact: true }).first()).toBeVisible();
    }
    await expect(screen.getByTestId('sidebar.settings')).toBeVisible();
    await app.screenshot(`sidebar-${appearance}`);
    await tapControl(screen, screen.getByRole('button', { name: '設定', exact: true }).last());
    await expect(screen.getByRole('switch')).not.toBeVisible();
    await expect(screen.getByText('Gmail', { exact: true })).not.toBeVisible();
    await expect(screen.getByText('AIモデル', { exact: true })).not.toBeVisible();
    await app.screenshot(`settings-topics-${appearance}`);
    for (const id of ['transcription', 'voice', 'recorderDevice', 'aiModel', 'summaryStyle', 'askAIMemory', 'integrations', 'workspace', 'appearance', 'privacy', 'data', 'recentlyDeleted', 'about', 'diagnostics']) {
      const row = screen.getByTestId(`settings.category.${id}`).first();
      await scrollToControl(screen, row);
      const box = await row.boundingBox();
      expect(box?.height).toBeGreaterThanOrEqual(44);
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
  await expect(screen.getByText('チームの作成と参加は、サービス接続後に利用できます。')).toBeVisible();
  await expect(screen.getByRole('button', { name: 'チームに参加', exact: true })).not.toBeVisible();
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
  await tapControl(screen.getByRole('button', { name: 'キャンセル', exact: true }));
  await expect(replace).toBeVisible();
});

test('settings polish: appearance preferences survive restart without changing records', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSettings(screen);
  await category(screen, 'appearance');
  const appearance = screen.getByRole('button', { name: /^外観/ }).first();
  const haptics = screen.getByRole('switch', { name: '触覚フィードバック', exact: true });
  await expect(appearance).toHaveAccessibleName(/システムに合わせる|ライト|ダーク/);
  await expect(haptics).toBeChecked();
  await tapControl(appearance);
  await tapControl(screen.getByRole('button', { name: 'ダーク', exact: true }));
  await tapControl(haptics);
  await expect(appearance).toHaveAccessibleName(/ダーク/);
  await expect(haptics).not.toBeChecked();
  await app.screenshot('appearance-preferences-dark');
  await app.restart();
  await openSettings(screen);
  await category(screen, 'appearance');
  await expect(appearance).toHaveAccessibleName(/ダーク/);
  await expect(haptics).not.toBeChecked();
  await tapControl(appearance);
  await tapControl(screen.getByRole('button', { name: 'システムに合わせる', exact: true }));
  await tapControl(haptics);
});

test('settings polish: relocated AI, recording, plan and connection controls remain reachable', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openSettings(screen);

  // Profile owns the account and plan controls.
  await tapControl(screen, screen.getByTestId('settings.profile').first());
  await expect(screen.getByPlaceholder('表示する名前')).toBeVisible();
  const plan = screen.getByRole('button', { name: /^プラン、/ });
  await scrollToControl(screen, plan);
  await tapControl(plan);
  await expect(screen.getByText(/購入・復元は準備中/)).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
  const planNote = screen.getByText('購入は未接続です。プランの変更は端末の設定のみで、課金されません。');
  await scrollToControl(screen, planNote);
  await expect(planNote).toBeVisible();
  for (const name of ['AIクレジット', '法人ライセンス']) {
    const row = screen.getByText(name, { exact: true });
    await scrollToControl(screen, row);
    await expect(row).toBeVisible();
  }
  await back(screen);

  await category(screen, 'transcription');
  await expect(screen.getByText('文字起こし方法', { exact: true })).toBeVisible();
  await expect(screen.getByText('主な言語', { exact: true })).toBeVisible();
  await app.screenshot('recording-transcription');
  await back(screen);

  await category(screen, 'voice');
  await expect(screen.getByText('声のプロフィール', { exact: true })).toBeVisible();
  await expect(screen.getByText('話者識別', { exact: true })).toBeVisible();
  await app.screenshot('recording-voice');
  await back(screen);

  await category(screen, 'recorderDevice');
  await expect(screen.getByTestId('recorder.omi')).toBeVisible();
  await expect(screen.getByText('書き出した音声を取り込む', { exact: true })).toBeVisible();
  await app.screenshot('recording-device');
  await back(screen);

  await category(screen, 'aiModel');
  await expect(screen.getByText('使用中のAI', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('settings.ai.engine')).toBeVisible();
  await app.screenshot('ai-model');
  await back(screen);

  await category(screen, 'summaryStyle');
  await expect(screen.getByText('要約スタイル', { exact: true })).toBeVisible();
  await expect(screen.getByText('要約テンプレート', { exact: true })).toBeVisible();
  await expect(screen.getByText('仕事・活動', { exact: true })).toBeVisible();
  await expect(screen.getByText('処理の状況', { exact: true })).toBeVisible();
  await app.screenshot('ai-summary-style');
  await back(screen);

  await category(screen, 'askAIMemory');
  await expect(screen.getByText('スキル', { exact: true })).toBeVisible();
  await expect(screen.getByText('メモリ', { exact: true })).toBeVisible();
  await expect(screen.getByText('常駐エージェント', { exact: true })).toBeVisible();
  await app.screenshot('ai-memory-skills');
  await back(screen);

  await category(screen, 'integrations');
  await expect(screen.getByText('Gmail', { exact: true })).toBeVisible();
  await expect(screen.getByText('スキル', { exact: true })).not.toBeVisible();
  await app.screenshot('integrations-topic');
  await tapControl(screen, screen.getByText('Gmail', { exact: true }));
  await expect(screen.getByText('未接続', { exact: true })).toBeVisible();
  await expect(screen.getByText('利用できません', { exact: true })).toBeVisible();
  await expect(screen.getByTestId('connector.requirement')).toBeVisible();
  await tapControl(screen, screen.getByRole('button', { name: '接続', exact: true }));
  await expect(screen.getByText(/Google OAuth|クライアントID|接続されていません|Gmailを接続/).first()).toBeVisible();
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
  await expect(screen.getByText('データの保存先と外部送信', { exact: true })).toBeVisible();
  await back(screen);
  await category(screen, 'data');
  await expect(screen.getByText('保存容量', { exact: true })).toBeVisible();
  await expect(screen.getByText('バックアップ', { exact: true })).toBeVisible();
  await expect(screen.getByText('保管された記録', { exact: true })).toHaveCount(0);
  await back(screen);
  await category(screen, 'recentlyDeleted');
  await expect(screen.getByText('最近削除した項目はありません', { exact: true })).toBeVisible();
  await back(screen);
  await category(screen, 'about');
  await expect(screen.getByText('ヘルプ', { exact: true })).toBeVisible();
  await expect(screen.getByText('利用規約', { exact: true })).toBeVisible();
  await expect(screen.getByText('プライバシーポリシー', { exact: true })).toBeVisible();
  await expect(screen.getByText('オープンソースライセンス', { exact: true })).toBeVisible();
  await expect(screen.getByText('データの保存先と外部送信', { exact: true })).toHaveCount(0);
  await tapControl(screen, screen.getByText('ヘルプ', { exact: true }));
  const privacyLink = screen.getByText('データの保存先と外部送信', { exact: true });
  await scrollToControl(screen, privacyLink);
  await expect(privacyLink).toBeVisible();
  await back(screen);
  const licenses = screen.getByText('オープンソースライセンス', { exact: true });
  await scrollToControl(screen, licenses);
  await tapControl(screen, licenses);
  await expect(screen.getByTestId('settings.openSourceLicenses')).toBeVisible();
});
