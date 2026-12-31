import { execFileSync } from 'node:child_process';
import { afterEach, test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, primeNotificationPermission, scrollToControl, tapControl, tapTab } from './ui-helpers';
import { captureTitled } from './visual-capture-helpers';

afterEach(async ({ device }) => { await device.setAppearance('light'); });

const settle = (ms = 850) => new Promise<void>(resolve => { setTimeout(resolve, ms); });

async function openSettings(screen: any) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
}

async function closeSettings(screen: any) {
  const close = screen.getByRole('button', { name: '閉じる', exact: true }).first();
  if (await close.isVisible().catch(() => false)) await tapControl(close);
  await settle(450);
}

async function category(screen: any, id: string) {
  for (let i = 0; i < 5 && !(await screen.getByTestId('settings.profile').first().isVisible().catch(() => false)); i++) {
    await screen.swipe({ from: { x: 195, y: 280 }, to: { x: 195, y: 660 }, duration: 450 });
  }
  const row = screen.getByTestId(`settings.category.${id}`).first();
  await revealCentered(screen, row);
  await tapControl(row);
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      await expect(screen.getByTestId('BackButton').first()).toBeVisible({ timeout: 4_000 });
      return;
    } catch {
      const retry = screen.getByTestId(`settings.category.${id}`).first();
      if (!(await retry.isVisible().catch(() => false))) throw new Error(`Category ${id} did not open`);
      await tapControl(retry);
    }
  }
  await expect(screen.getByTestId('BackButton').first()).toBeVisible();
}

async function openSettingsProfile(screen: any) {
  const profile = screen.getByTestId('settings.profile').first();
  for (let attempt = 0; attempt < 6; attempt++) {
    const box = await profile.boundingBox().catch(() => null);
    if (box) {
      const center = box.y + box.height / 2;
      if (center >= 165 && center <= 300) break;
      if (center < 165) {
        await screen.swipe({ from: { x: 190, y: 300 }, to: { x: 190, y: 470 }, duration: 420 });
        await settle(250);
        continue;
      }
    }
    break;
  }
  await expect(profile).toBeVisible();
  await tapControl(profile);
  await expect(screen.getByPlaceholder('表示する名前')).toBeVisible();
}

async function back(screen: any) {
  await tapControl(screen.getByTestId('BackButton').first());
  await settle(400);
}

async function backToSettingsRoot(screen: any) {
  for (let i = 0; i < 5; i++) {
    if (await screen.getByTestId('settings.profile').first().isVisible().catch(() => false)) return;
    const row = screen.getByTestId('settings.profile').first();
    if (!(await row.isVisible().catch(() => false))) {
      const button = screen.getByTestId('BackButton').first();
      if (await button.isVisible().catch(() => false)) {
        await tapControl(button);
        await settle(400);
        continue;
      }
    }
    break;
  }
  await expect(screen.getByTestId('settings.profile').first()).toBeVisible();
}

async function backToRoot(screen: any) {
  for (let i = 0; i < 10; i++) {
    if (await screen.getByLabel('メニュー').first().isVisible().catch(() => false)) return;
    const close = screen.getByRole('button', { name: '閉じる', exact: true }).first();
    if (await close.isVisible().catch(() => false)) {
      await tapControl(close);
      await settle(450);
      continue;
    }
    const button = screen.getByTestId('BackButton').first();
    if (await button.isVisible().catch(() => false)) {
      await tapControl(button);
      await settle(450);
      continue;
    }
    const titledBack = screen.getByRole('button', { name: '戻る', exact: true }).first();
    if (await titledBack.isVisible().catch(() => false)) {
      await tapControl(titledBack);
      await settle(450);
      continue;
    }
    const cancel = screen.getByRole('button', { name: 'やめる', exact: true }).first();
    if (await cancel.isVisible().catch(() => false)) {
      await tapControl(cancel);
      await settle(450);
      continue;
    }
    // A sheet dismissal or appearance change can leave one stale tree read.
    await settle(600);
  }
  await expect(screen.getByLabel('メニュー').first()).toBeVisible();
}

async function captureBoth(app: any, device: any, screen: any, name: string) {
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(650);
    expect(await captureTitled(app, screen, `${name}-${appearance}`)).toBe(true);
  }
  await device.setAppearance('light');
}

async function addScreenReviewSamples(screen: any) {
  await openSettings(screen);
  await category(screen, 'diagnostics');
  const add = screen.getByTestId('screenReview.samples.add');
  await scrollToControl(screen, add);
  await tapControl(add);
  await expect(screen.getByTestId('sidebar.settings')).not.toBeVisible();
  await expect(screen.getByRole('button', { name: /^画面確認（サンプル）、/ })).toBeVisible();
}

async function openLaunchFixture(app: any, device: any, screen: any, fixture: string) {
  const identity = await device.foregroundApp();
  const bundleId = identity.bundleId!;
  await device.closeApp();
  await device.openApp(bundleId, { relaunch: true, launchArguments: ['-MEMORA_UI_PREVIEW', fixture] });
  await settle(900);
}

test('visual regression: added settings, sheets and offline screens', { timeout: 1_800_000 }, async ({ app, device, screen }) => {
  await launchMemoraFresh(app, device, screen);
  await openSettings(screen);

  // Profile, appearance, summary, voice.
  await openSettingsProfile(screen);
  await captureBoth(app, device, screen, 'qa-settings-profile');
  await back(screen);

  await category(screen, 'appearance');
  await expect(screen.getByText('明るさ', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-settings-appearance');
  await back(screen);

  await category(screen, 'summaryStyle');
  await expect(screen.getByText('要約のしかた', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-settings-summary');
  await back(screen);

  await category(screen, 'voice');
  await expect(screen.getByText('自分の声', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-settings-voice');
  await back(screen);

  // Help -> question and its settings link.
  await category(screen, 'about');
  await expect(screen.getByText('ヘルプ', { exact: true })).toBeVisible();
  await tapControl(screen.getByText('ヘルプ', { exact: true }));
  for (const question of ['録音するには', '文字起こしがうまくいかない時', '記録をなくさないために', 'iPhoneの外に送るもの', 'ロック']) {
    await expect(screen.getByRole('button', { name: question, exact: true })).toBeVisible();
  }
  await captureBoth(app, device, screen, 'qa-settings-notes');
  await tapControl(screen.getByRole('button', { name: 'iPhoneの外に送るもの', exact: true }));
  await expect(screen.getByText(/ロックと外部送信.*クラウドAI/)).toBeVisible();
  const privacyLink = screen.getByRole('button', { name: 'ロックと外部送信を開く', exact: true });
  await scrollToControl(screen, privacyLink);
  await tapControl(privacyLink);
  await expect(screen.getByText('iPhoneの外へ送るもの', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-settings-privacy');
  await back(screen);
  await back(screen);
  await back(screen);

  // Backup and recently deleted.
  await category(screen, 'data');
  await expect(screen.getByText('容量とバックアップ', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-settings-backup');
  await back(screen);
  await category(screen, 'recentlyDeleted');
  await expect(screen.getByText('最近削除した項目はありません', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-recently-deleted');
  await back(screen);

  // Memory & skills, then the skills list.
  await category(screen, 'askAIMemory');
  await expect(screen.getByText('記憶を使う', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-ai-memory-skills');
  await tapControl(screen.getByTestId('settings.memory.addSkill'));
  await expect(screen.getByPlaceholder('スキルを検索')).toBeVisible();
  await captureBoth(app, device, screen, 'qa-skills');
  await back(screen);
  await back(screen);

  // AI service key sheet and model limits.
  await category(screen, 'aiModel');
  const advanced = screen.getByTestId('settings.ai.advanced').first();
  await scrollToControl(screen, advanced);
  await tapControl(advanced);
  const services = screen.getByTestId('settings.ai.services').first();
  await scrollToControl(screen, services);
  await tapControl(services);
  await expect(screen.getByText('AIサービスとモデル', { exact: true }).last()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'キーを入れる', exact: true }));
  await expect(screen.getByText('APIキー', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-api-key');
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }).first());
  await settle(500);
  const capabilities = screen.getByRole('button', { name: /長い会議もそのまま読めます/ }).first();
  await scrollToControl(screen, capabilities);
  await tapControl(capabilities);
  await expect(screen.getByText('選択中のモデル', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-model-capabilities');
  await tapControl(screen.getByTestId('modelCapabilities.details'));
  await expect(screen.getByText('このモデルの数値', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-model-capabilities-details');
  await back(screen);
  await back(screen);
  await expect(screen.getByText('モデルの上限', { exact: true })).toHaveCount(0);
  await back(screen);
  await back(screen);

  // Plan and AI credits from the profile.
  await openSettingsProfile(screen);
  const credits = screen.getByText('AIクレジット', { exact: true }).last();
  await scrollToControl(screen, credits);
  await tapControl(credits);
  await expect(screen.getByText('利用状況', { exact: true }).first()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-ai-credits');
  await back(screen);
  const planRow = screen.getByRole('button', { name: /^プラン、/ }).first();
  await scrollToControl(screen, planRow);
  await tapControl(planRow);
  await expect(screen.getByText('これから出るプラン', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-plan');
  await tapControl(screen.getByRole('button', { name: '戻る', exact: true }).first());
  await settle(500);
  await back(screen);
  await closeSettings(screen);

  // Sample-backed screens.
  await addScreenReviewSamples(screen);

  // 参加者: meeting detail -> participants row -> AddPeopleSheet.
  await tapTab(screen, 'ホーム');
  const readyRow = screen.getByRole('button', { name: /^06 要約済み（サンプル）、/ }).first();
  for (let i = 0; i < 12 && !(await readyRow.isVisible().catch(() => false)); i++) {
    await screen.swipe({ from: { x: 190, y: 540 }, to: { x: 190, y: 260 }, duration: 450 });
  }
  await tapControl(readyRow);
  await expect(screen.getByText('記録', { exact: true }).first()).toBeVisible();
  const participants = screen.getByRole('pop-up-button', { name: /^参加者、/ }).first();
  await tapControl(participants);
  await tapControl(screen.getByRole('button', { name: '参加者を直す', exact: true }));
  await expect(screen.getByText('参加者', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-people-picker');
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).first());
  await backToRoot(screen);

  // Person edit from People.
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name: '人物', exact: true }).last());
  const personRow = screen.getByRole('button', { name: /^田中（サンプル）/ }).first();
  await expect(personRow).toBeVisible();
  await tapControl(personRow);
  await expect(screen.getByText('田中（サンプル）', { exact: true }).last()).toBeVisible();
  await tapControl(screen.getByLabel('その他').last());
  await tapControl(screen.getByRole('button', { name: '編集', exact: true }));
  await expect(screen.getByText('人物を編集', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-person-edit');
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }).first());
  await settle(450);
  await backToRoot(screen);

  // Note compose from the sample folder intake.
  const sampleFolder = screen.getByRole('button', { name: /^画面確認（サンプル）、/ }).first();
  await scrollToControl(screen, sampleFolder);
  await tapControl(sampleFolder);
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByLabel('その他').last());
  await tapControl(screen.getByRole('button', { name: '追加', exact: true }));
  const attachRow = screen.getByRole('button', { name: 'ファイル・リンク・写真', exact: true });
  await tapControl(attachRow);
  await expect(screen.getByText('メモと資料', { exact: true }).first()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'メモを書く', exact: true }));
  await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible();
  await expect(screen.getByRole('textbox', { name: 'ノート本文', exact: true })).toBeFocused();
  await captureBoth(app, device, screen, 'qa-note-compose');
  await backToRoot(screen);

  // Glossary from transcription settings.
  await openSettings(screen);
  await category(screen, 'transcription');
  await tapControl(screen.getByTestId('settings.glossary'));
  await expect(screen.getByText('用語集', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-glossary');
  await back(screen);
  await back(screen);
  await closeSettings(screen);

  // Slide editor from the sample folder's slides artifact.
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: /^画面確認（サンプル）、/ }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).last());
  await expect(screen.getByRole('button', { name: '成果物', exact: true }).last()).toBeSelected();
  const slideDoc = screen.getByRole('button', { name: /^画面確認のスライド（サンプル）/ }).first();
  await scrollToControl(screen, slideDoc);
  await tapControl(slideDoc);
  await expect(screen.getByText('スライド', { exact: true }).last()).toBeVisible();
  await tapControl(screen.getByLabel('その他').last());
  await tapControl(screen.getByRole('button', { name: '編集', exact: true }));
  await expect(screen.getByText('この1枚', { exact: true }).last()).toBeVisible();
  await tapControl(screen.getByText('並べ方', { exact: true }).last());
  await expect(screen.getByText('スライドを編集', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-slide-editor');

  // Display fixtures for screens that require a large PDF / chosen photo /
  // existing proposal / earlier page revisions.
  await openLaunchFixture(app, device, screen, 'page-history-fixture');
  await expect(screen.getByText('変更履歴', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-page-history');

  await openLaunchFixture(app, device, screen, 'record-edit-fixture');
  await expect(screen.getByText('変更案', { exact: true }).last()).toBeVisible();
  await expect(screen.getByRole('button', { name: '変更を保存', exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-record-edit');

  await openLaunchFixture(app, device, screen, 'answer-share-fixture');
  await expect(screen.getByText('整えた回答を共有', { exact: true }).last()).toBeVisible();
  await settle(1200);
  await captureBoth(app, device, screen, 'qa-answer-share-image');

  await openLaunchFixture(app, device, screen, 'photo-edit-fixture');
  await expect(screen.getByText('写真を直す', { exact: true }).last()).toBeVisible();
  await settle(1000);
  await captureBoth(app, device, screen, 'qa-photo-editor');

  await openLaunchFixture(app, device, screen, 'pdf-partition-fixture');
  await expect(screen.getByText('PDFを分けて追加', { exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-pdf-partition');

  await openLaunchFixture(app, device, screen, 'ask-offline-fixture');
  await expect(screen.getByText('つながっていません', { exact: true }).last()).toBeVisible();
  await expect(screen.getByText('質問は残してあります', { exact: true }).last()).toBeVisible();
  await expect(screen.getByRole('button', { name: 'もう一度送る', exact: true }).last()).toBeVisible();
  await captureBoth(app, device, screen, 'qa-ask-offline');

});


async function revealCentered(screen: any, control: any, tries = 14) {
  for (let i = 0; i < tries; i++) {
    if (await control.isVisible().catch(() => false)) {
      const box = await control.boundingBox().catch(() => null);
      if (box) {
        const center = box.y + box.height / 2;
        if (center > 190 && center < 520) return;
        if (center <= 190) {
          await screen.swipe({ from: { x: 187, y: 300 }, to: { x: 187, y: 580 }, duration: 420 });
          await settle(250);
          continue;
        }
      } else return;
    }
    await screen.swipe({ from: { x: 187, y: 540 }, to: { x: 187, y: 240 }, duration: 450 });
    await settle(200);
  }
  await expect(control).toBeVisible();
}

async function captureIllustration(app: any, device: any, screen: any, name: string) {
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(650);
    expect(await captureTitled(app, screen, `${name}-${appearance}`)).toBe(true);
  }
  await device.setAppearance('light');
}

test('visual regression: illustration empty states across the app', { timeout: 1_200_000 }, async ({ app, device, screen }) => {
  await launchMemoraFresh(app, device, screen);
  const fixture = async (name: string) => {
    await openLaunchFixture(app, device, screen, name);
  };
  const backAny = async () => {
    const button = screen.getByTestId('BackButton').first();
    if (await button.isVisible().catch(() => false)) await tapControl(button);
    else {
      const titled = screen.getByRole('button', { name: '戻る', exact: true }).first();
      if (await titled.isVisible().catch(() => false)) await tapControl(titled);
    }
    for (let attempt = 0; attempt < 6; attempt++) {
      await settle(250);
      if (!(await button.isVisible().catch(() => false))) return;
    }
  };

  // Star: empty favorites.
  await tapTab(screen, 'ライブラリ');
  await tapControl(screen.getByRole('button', { name: /^お気に入り/ }).first());
  await expect(screen.getByText('お気に入りはありません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-star');
  await backAny();

  // Easel: empty artifacts.
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).last());
  await expect(screen.getByText('成果物はまだありません', { exact: true }).first()).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-easel');
  await backAny();

  // Glossary: list-embedded illustration.
  await openSettings(screen);
  await category(screen, 'transcription');
  await tapControl(screen.getByTestId('settings.glossary'));
  await expect(screen.getByText('用語はまだありません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-glossary');
  await backAny();
  await backAny();

  // Draft: discarded Ask AI drafts.
  await category(screen, 'data');
  const draft = screen.getByText('Ask AIの下書き', { exact: true }).last();
  await revealCentered(screen, draft);
  await tapControl(draft);
  await expect(screen.getByText('退避した下書きはありません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-draft');
  await backAny();
  await backAny();
  await closeSettings(screen);

  // Shelf: journal archive list-embedded illustration.
  await tapTab(screen, 'ジャーナル');
  await tapControl(screen.getByRole('button', { name: 'その他', exact: true }).first());
  await tapControl(screen.getByRole('button', { name: 'これまでの記録', exact: true }));
  await expect(screen.getByText('保管された記録はありません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-shelf');
  await backAny();

  // Telescope: research watch list.
  await tapTab(screen, 'ホーム');
  await openSettings(screen);
  await category(screen, 'aiModel');
  const webSearch = screen.getByTestId('settings.ai.webSearch').first();
  await revealCentered(screen, webSearch);
  await tapControl(webSearch);
  const watch = screen.getByText('調査テーマの監視', { exact: true }).last();
  await revealCentered(screen, watch);
  await tapControl(watch);
  await expect(screen.getByText('監視中のテーマはありません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-telescope');
  await backAny();
  await backAny();
  await backAny();
  await closeSettings(screen);

  // Omi and other recorder pairing cards (two-line text).
  await fixture('device-select');
  await expect(screen.getByText('Omiデバイスと接続', { exact: true })).toBeVisible();
  await expect(screen.getByText('Bluetoothで検索', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-omi');
  await device.setAppearance('dark');
  await settle(650);
  expect(await captureTitled(app, screen, 'qa-illustration-nearby-dark')).toBe(true);
  await device.setAppearance('light');
  await settle(650);
  expect(await captureTitled(app, screen, 'qa-illustration-nearby-light')).toBe(true);

  // Gone: missing meeting.
  await fixture('missing-meeting-fixture');
  await expect(screen.getByText('ノートが見つかりません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-gone');

  // Camera: missing photo.
  await fixture('photo-unavailable-fixture');
  await expect(screen.getByText('写真を表示できません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-camera');

  // Phone: contacts not connected.
  await fixture('dialer-fixture');
  await tapControl(screen.getByRole('button', { name: '連絡先', exact: true }));
  await expect(screen.getByText('連絡先がつながっていません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-phone');

  // Flag: recording details with no important marks.
  await fixture('recording');
  await settle(900);
  await screen.swipe({ from: { x: 187, y: 560 }, to: { x: 187, y: 220 }, duration: 500 });
  const details = screen.getByTestId('recording.details');
  await expect(details).toBeVisible();
  await tapControl(details);
  await tapControl(screen.getByRole('button', { name: '重要マーク', exact: true }));
  await expect(screen.getByText('重要マークはありません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-flag');

  // Tape: an empty transcript.
  await fixture('tape-empty');
  await expect(screen.getByText('文字起こし未作成（表示確認用）', { exact: true }).last()).toBeVisible();
  await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }).first());
  await expect(screen.getByText('文字起こしはありません', { exact: true })).toBeVisible();
  await settle(900);
  await captureIllustration(app, device, screen, 'qa-illustration-tape');

  // Stamp and signpost: empty decision and open-question ledgers.
  await fixture('home-samples');
  await tapTab(screen, 'ライブラリ');
  const folder = screen.getByRole('button', { name: /^画面確認（サンプル）、/ }).first();
  await revealCentered(screen, folder);
  await tapControl(folder);
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  const knowledge = screen.getByRole('button', { name: /決定事項と決まっていないこと/ }).first();
  await revealCentered(screen, knowledge);
  await tapControl(knowledge);
  await settle(700);
  await tapControl(screen.getByLabel('決定の履歴').last());
  await tapControl(screen.getByRole('button', { name: '決定の履歴', exact: true }));
  await expect(screen.getByText('決まったことはまだありません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-stamp');
  await tapControl(screen.getByRole('button', { name: 'まだ決まっていない', exact: true }));
  await expect(screen.getByText('まだ決まっていないことはありません', { exact: true })).toBeVisible();
  await captureIllustration(app, device, screen, 'qa-illustration-signpost');
});

async function acceptPendingNotificationAlert(app: any, screen: any) {
  const allow = screen.getByRole('button', { name: '許可', exact: true });
  try {
    await expect(allow).toBeVisible({ timeout: 3_000 });
    await tapControl(allow);
    // The accessibility bridge is stale after a system alert until a new
    // process attaches; relaunch before driving the app UI.
    await app.restart();
  } catch {}
}

async function launchMemoraFresh(app: any, device: any, screen: any) {
  await device.installApp(undefined, { reinstall: true });
  await app.restart();
  await acceptPendingNotificationAlert(app, screen);
  await expect.poll(async () => await screen.getByLabel('メニュー').first().isVisible().catch(() => false)).toBe(true);
}

test('visual regression: file icon review samples in library, folder, artifacts and Ask AI', { timeout: 900_000 }, async ({ app, device, screen }) => {
  await launchMemoraFresh(app, device, screen);

  // Library search results show the file rows from the unfiled/folder set.
  await openLaunchFixture(app, device, screen, 'file-icons');
  await expect(screen.getByRole('button', { name: /^ファイルの見本（サンプル）、/ }).first()).toBeVisible({ timeout: 20_000 });
  await tapControl(screen.getByRole('button', { name: 'ライブラリを検索', exact: true }).first());
  const query = screen.getByTestId('collection.search.input');
  await expect(query).toBeFocused();
  await query.pressSequentially('見本');
  await query.press('Enter');
  await expect(screen.getByText('売上表（サンプル）.xlsx', { exact: false }).first()).toBeVisible();
  await expect(screen.getByText('提案書（サンプル）.pdf', { exact: false }).first()).toBeVisible();
  await settle(1_000);
  await captureBoth(app, device, screen, 'qa-file-icons-library');
  await tapControl(screen.getByTestId('collection.search.cancel'));
  await expect(screen.getByTestId('collection.search.input')).not.toBeVisible();

  // The folder's files tab with table, PDF, text and audio sources.
  await tapControl(screen.getByRole('button', { name: /^ファイルの見本（サンプル）、/ }).first());
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  await expect(screen.getByText('売上表（サンプル）.xlsx', { exact: true })).toBeVisible();
  await screen.swipe({ from: { x: 195, y: 520 }, to: { x: 195, y: 300 }, duration: 500 });
  await expect(screen.getByText('会議の録音（サンプル）.m4a', { exact: true })).toBeVisible();
  await settle();
  await captureBoth(app, device, screen, 'qa-file-icons-folder');
  await tapControl(screen.getByTestId('BackButton').first());

  // Artifacts list uses the same file tiles for generated file formats.
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name: '成果物', exact: true }).last());
  await expect(screen.getByText('見積書（サンプル）.xlsx', { exact: false }).first()).toBeVisible();
  await expect(screen.getByText('説明資料（サンプル）.pdf', { exact: false }).first()).toBeVisible();
  await settle();
  await captureBoth(app, device, screen, 'qa-file-icons-artifacts');

  // Ask AI composer attachment strip shows the file icon instead of a paperclip.
  await openLaunchFixture(app, device, screen, 'file-icons-attachment');
  await expect(screen.getByTestId('root.tab.askAI')).toBeSelected();
  await expect(screen.getByText('メモ（サンプル）.txt', { exact: true })).toBeVisible({ timeout: 20_000 });
  await settle(1_000);
  await captureBoth(app, device, screen, 'qa-file-icons-attachment');
});

test('visual regression: quiet Ask AI aurora contexts', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  for (const [fixture, name] of [
    ['askai-motion-thinking-frozen', 'qa-ask-thinking'],
    ['askai-motion-answering-frozen', 'qa-ask-answering'],
  ] as const) {
    await openLaunchFixture(app, device, screen, fixture);
    await expect(screen.getByTestId('root.tab.askAI')).toBeSelected();
    await expect(screen.getByText('Ask AI', { exact: true }).first()).toBeVisible();
    await settle(2_600);
    await captureBoth(app, device, screen, name);
  }
  await openLaunchFixture(app, device, screen, 'askai-motion-long-frozen');
  await expect(screen.getByTestId('root.tab.askAI')).toBeSelected();
  await expect(screen.getByText('Ask AI', { exact: true }).first()).toBeVisible();
  await settle(2_700);
  for (let swipe = 0; swipe < 20; swipe++) {
    // Start above the centred jump arrow (48 pt plus its bottom offset) so a
    // swipe on the 375 pt phone scrolls the conversation instead of pressing it.
    await screen.swipe({ from: { x: 187, y: 430 }, to: { x: 187, y: 150 }, duration: 420 });
  }
  await settle(1_200);
  for (const appearance of ['light', 'dark'] as const) {
    await device.setAppearance(appearance);
    await settle(900);
    await captureTitled(app, screen, `qa-ask-scrolled-${appearance}`);
  }
  await device.setAppearance('light');
});

test('visual regression: cloud consent before sending', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openLaunchFixture(app, device, screen, 'cloud-consent');
  const consentSheet = screen.getByTestId('cloudConsent.sheet');
  await expect(consentSheet).toBeVisible();
  await expect(screen.getByText('DeepSeekへ送る前に確認します', { exact: true })).toBeVisible();
  await expect(screen.getByText('質問や依頼の文', { exact: true })).toBeVisible();
  await expect(screen.getByText('選んでいない記録', { exact: true })).toBeVisible();
  const agree = screen.getByTestId('cloudConsent.agree');
  const cancel = screen.getByTestId('cloudConsent.cancel');
  await expect(agree).toBeVisible();
  await expect(cancel).toBeVisible();
  const agreeBox = await agree.boundingBox();
  const cancelBox = await cancel.boundingBox();
  expect(agreeBox && agreeBox.y > 500 && agreeBox.height >= 44).toBe(true);
  expect(cancelBox && cancelBox.y > agreeBox!.y && cancelBox.height >= 44).toBe(true);
  await settle();
  await captureBoth(app, device, screen, 'qa-cloud-consent');
  await tapControl(cancel);
  await expect(consentSheet).not.toBeVisible();
  await expect(screen.getByText('DeepSeekへ送る前に確認します', { exact: true })).toHaveCount(0);
});

test('visual regression: microphone denied alert', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await device.installApp(undefined, { reinstall: true });
  await device.setPermission('microphone', 'deny');
  await app.restart();
  await acceptPendingNotificationAlert(app, screen);
  await expect.poll(async () => await screen.getByLabel('メニュー').first().isVisible().catch(() => false)).toBe(true);
  await tapControl(screen.getByLabel('追加メニュー').first());
  await tapControl(screen.getByRole('button', { name: '録音する', exact: true }));
  await expect(screen.getByText('マイクへのアクセスが必要です', { exact: true })).toBeVisible();
  await captureBoth(app, device, screen, 'qa-mic-permission-denied');
  await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }));
});

test('visual regression: largest Dynamic Type on eight key screens', { timeout: 1_500_000 }, async ({ app, device, screen }) => {
  const udid = process.env.MEMORA_E2E_SIMULATOR;
  if (!udid) throw new Error('MEMORA_E2E_SIMULATOR is required to set Dynamic Type on the dedicated simulator');
  const size = (...args: string[]) => execFileSync('xcrun', ['simctl', 'ui', udid, 'content_size', ...args], { encoding: 'utf8' }).trim();
  const previous = size();
  if (!/^(extra-small|small|medium|large|extra-large|extra-extra-large|extra-extra-extra-large|accessibility-medium|accessibility-large|accessibility-extra-large|accessibility-extra-extra-large|accessibility-extra-extra-extra-large)$/.test(previous)) {
    throw new Error('Unknown text size; refusing to alter the simulator setting');
  }
  try {
    await device.installApp(undefined, { reinstall: true });
    await device.setPermission('microphone', 'grant');
    await app.restart();
    await acceptPendingNotificationAlert(app, screen);
    for (let i = 0; i < 4; i++) {
      try {
        await expect(screen.getByLabel('メニュー').first()).toBeVisible({ timeout: 6_000 });
        break;
      } catch {
        await app.restart();
        await settle(800);
      }
    }
    await expect(screen.getByLabel('メニュー').first()).toBeVisible();
    // Grant notification permission once at the default size; the system
    // prompt cannot be driven reliably while the app is at AX XXXL.
    await primeNotificationPermission(app, device, screen);
    // Discarding the probe record marks Home as no longer first-run; launch
    // the same install with the first-run preference off for the Home review.
    const identity = await device.foregroundApp();
    await device.closeApp();
    await device.openApp(identity.bundleId!, {
      relaunch: true,
      launchArguments: ['-memora.home.hasEverHadRecord', 'NO'],
    });
    await settle(600);
    size('accessibility-extra-extra-extra-large');
    await settle(900);
    await expect.poll(async () => await screen.getByLabel('メニュー').first().isVisible().catch(() => false)).toBe(true);

    // Home, Library and Ask AI with the deterministic review samples.
    await expect(screen.getByTestId('root.tab.home')).toBeSelected();
    await settle(900);
    await captureBoth(app, device, screen, 'qa-ax-home');
    await tapTab(screen, 'ライブラリ');
    await expect(screen.getByTestId('root.tab.files')).toBeSelected();
    await settle(800);
    await captureBoth(app, device, screen, 'qa-ax-library');

    await addScreenReviewSamples(screen);
    await tapTab(screen, 'ホーム');
    await settle(900);
    await expect(screen.getByTestId('root.tab.home')).toBeSelected();
    await captureBoth(app, device, screen, 'qa-ax-home-populated');

    await tapTab(screen, 'Ask AI');
    await expect(screen.getByTestId('ai.agentSuggestions')).toBeVisible();
    await captureBoth(app, device, screen, 'qa-ax-ask-ai');

    await openSettings(screen);
    await captureBoth(app, device, screen, 'qa-ax-settings');
    await closeSettings(screen);

    // Meeting summary and transcript.
    await tapTab(screen, 'ホーム');
    for (let i = 0; i < 10; i++) {
      await screen.swipe({ from: { x: 190, y: 180 }, to: { x: 190, y: 470 }, duration: 350 });
    }
    await settle(350);
    const readyRow = screen.getByRole('button', { name: /^06 要約済み（サンプル）、/ }).first();
    let readyOpened = false;
    for (let openAttempt = 0; openAttempt < 3 && !readyOpened; openAttempt += 1) {
      for (let i = 0; i < 40; i++) {
        let box: any = null;
        if (await readyRow.isVisible().catch(() => false)) {
          box = await readyRow.boundingBox().catch(() => null);
        }
        // At AX XXXL the row is taller than the 130...450 band; only its top
        // needs to sit below the bar and above the tall composer.
        if (box && box.y >= 130 && box.y <= 360) break;
        if (box && box.y < 130) {
          await screen.swipe({ from: { x: 190, y: 230 }, to: { x: 190, y: 380 }, duration: 300 });
        } else {
          await screen.swipe({ from: { x: 190, y: 420 }, to: { x: 190, y: 250 }, duration: 300 });
        }
        await settle(180);
      }
      const box = await readyRow.boundingBox().catch(() => null);
      if (!box) continue;
      await tapControl(readyRow).catch(() => {});
      try {
        await expect(screen.getByTestId('BackButton').first()).toBeVisible({ timeout: 4_000 });
        readyOpened = true;
      } catch {
        await settle(300);
      }
    }
    await expect(screen.getByTestId('BackButton').first()).toBeVisible({ timeout: 10_000 });
    await settle(800);
    await captureBoth(app, device, screen, 'qa-ax-meeting-summary');
    // At accessibility sizes the section picker collapses into a menu.
    const picker = screen.getByRole('button', { name: /^表示する項目/ }).last();
    await scrollToControl(screen, picker, { minimumY: 180, maximumY: 460 });
    await tapControl(picker);
    await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }).last());
    await settle(800);
    // Scroll the transcript body above the tall composer at AX XXXL.
    // Bring the 1:18 segment into the readable band so every width captures
    // the same place instead of depending on swipe inertia.
    const transcriptAnchor = screen.getByText('1:18', { exact: true }).first();
    await scrollToControl(screen, transcriptAnchor, { minimumY: 140, maximumY: 600 });
    await settle(600);
    await captureBoth(app, device, screen, 'qa-ax-transcript');

    // Task edit.
    await backToRoot(screen);
    await tapControl(screen.getByLabel('メニュー').first());
    await expect(screen.getByTestId('sidebar.navigation')).toBeVisible();
    const taskDestination = screen.getByRole('button', { name: 'タスク', exact: true }).last();
    for (let i = 0; i < 10 && !await taskDestination.isVisible().catch(() => false); i++) {
      await screen.swipe({ from: { x: 150, y: 520 }, to: { x: 150, y: 260 }, duration: 400 });
      await settle(350);
    }
    await tapControl(taskDestination);
    await expect(screen.getByRole('button', { name: 'タスクを追加', exact: true }).last()).toBeVisible();
    // The old sample task waits in resting tasks now; bring it back first.
    const resting = screen.getByTestId('tasks.resting').first();
    for (let i = 0; i < 8; i += 1) {
      if (await resting.isVisible().catch(() => false)) break;
      await screen.swipe({ from: { x: 190, y: 420 }, to: { x: 190, y: 250 }, duration: 300 });
      await settle(200);
    }
    await tapControl(resting);
    const sampleTaskTitle = 'サンプル：文字起こしと要約の画面を確認する';
    const moveBack = screen.getByRole('button', { name: `${sampleTaskTitle}は、まだやる`, exact: true });
    await expect(moveBack).toBeVisible({ timeout: 8_000 });
    await tapControl(moveBack);
    await expect(moveBack).toHaveCount(0, { timeout: 5_000 });
    await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }).last());
    const task = screen.getByRole('button', { name: /^サンプル：文字起こしと要約の画面を確認する、/ }).first();
    for (let i = 0; i < 8; i++) {
      if (await task.isVisible().catch(() => false)) {
        const box = await task.boundingBox().catch(() => null);
        if (box && box.y >= 140 && box.y <= 320) break;
      }
      await screen.swipe({ from: { x: 190, y: 420 }, to: { x: 190, y: 250 }, duration: 300 });
      await settle(200);
    }
    const taskBox = await task.boundingBox();
    if (!taskBox) throw new Error('Task row is not measurable');
    await settle(500);
    for (let attempt = 0; attempt < 3; attempt += 1) {
      await tapControl(task).catch(() => {});
      try {
        await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible({ timeout: 4_000 });
        break;
      } catch {
        await settle(400);
      }
    }
    await expect(screen.getByRole('textbox', { name: 'タイトル', exact: true })).toBeVisible({ timeout: 8_000 });
    await captureBoth(app, device, screen, 'qa-ax-task-edit');
    await tapControl(screen.getByRole('button', { name: 'やめる', exact: true }).first());
    await settle(500);
    await tapTab(screen, 'ホーム');
    await expect(screen.getByTestId('root.tab.home')).toBeSelected();

    // Recording sheet at the largest text size.
    await tapControl(screen.getByLabel('追加メニュー').first());
    await tapControl(screen.getByRole('button', { name: '録音する', exact: true }));
    // The first recording may be when the notification prompt finally appears.
    const notificationAllow = screen.getByRole('button', { name: '許可', exact: true });
    try {
      await expect(notificationAllow).toBeVisible({ timeout: 2_000 });
      await tapControl(notificationAllow);
    } catch {}
    await expect(screen.getByRole('button', { name: '一時停止', exact: true })).toBeVisible();
    await settle(900);
    await captureBoth(app, device, screen, 'qa-ax-recording');
    await screen.swipe({ from: { x: 200, y: 600 }, to: { x: 200, y: 200 }, duration: 500 });
    await expect(screen.getByTestId('recording.options')).toBeVisible();
    await tapControl(screen.getByTestId('recording.options'));
    await tapControl(screen.getByText('録音を破棄', { exact: true }));
    await tapControl(screen.getByTestId('recording.discard.confirm'));
  } finally {
    size(previous);
    await device.setAppearance('light');
  }
});
