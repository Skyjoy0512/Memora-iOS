import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, requireRootMenu, scrollToControl, selectFolderSection, tapControl, tapTab } from './ui-helpers';

async function openDiagnostics(screen: any) {
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const diagnostics = screen.getByTestId('settings.category.diagnostics');
  await scrollToControl(screen, diagnostics);
  await tapControl(diagnostics);
}

async function addSamples(screen: any) {
  await openDiagnostics(screen);
  const add = screen.getByTestId('screenReview.samples.add');
  await scrollToControl(screen, add);
  await tapControl(add);
}

test('screen review samples persist without replacing existing content or duplicating states', { timeout: 300_000 }, async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await openDiagnostics(screen);
  const sample = screen.getByTestId('summary.sample.open');
  await scrollToControl(screen, sample);
  await tapControl(sample);
  await tapControl(screen.getByTestId('BackButton'));
  // Home is the record timeline after the Library became a folder browser.
  await tapTab(screen, 'ホーム');
  const original = screen.getByRole('button', { name: /^発売準備ミーティング（サンプル）、/ });
  await expect(original).toBeVisible();
  await addSamples(screen);
  // Adding review samples routes to the Library folder browser.
  await tapTab(screen, 'ホーム');
  const first = screen.getByRole('button', { name: /^01 文字起こし前（サンプル）、/ });
  await expect(first).toBeVisible();
  await addSamples(screen);
  await tapTab(screen, 'ホーム');
  await screen.swipe({ from: { x: 220, y: 300 }, to: { x: 220, y: 750 }, duration: 500 });
  await screen.swipe({ from: { x: 220, y: 300 }, to: { x: 220, y: 750 }, duration: 500 });
  await expect(first).toBeVisible();
  await expect(first).toHaveCount(1);
  await app.restart();
  await requireRootMenu(app, screen);
  await tapTab(screen, 'ホーム');
  await expect(first).toBeVisible();
  await app.screenshot('screen-review-library');

  const states = [
    ['01 文字起こし前', '文字起こしする'], ['02 要約前', '要約する'],
    ['03 取り込み中', '準備しています'], ['04 文字起こし中', '準備しています'],
    ['05 要約中', '準備しています'], ['06 要約済み', ''],
    ['07 文字起こし失敗', 'もう一度試す'], ['08 要約失敗', 'もう一度要約する'],
  ];
  for (const [title, action] of states) {
    const row = screen.getByRole('button', { name: new RegExp(`^${title}（サンプル）、`) });
    // The composer floats over the bottom of the list, so a row that reads as
    // visible there would take a tap meant for the tab row underneath it.
    await scrollToControl(screen, row, { minimumY: 220, maximumY: 700 });
    const box = await row.boundingBox();
    if (!box) throw new Error('sample row has no frame');
    await screen.tapAt({ x: box.x + box.width / 2, y: box.y + box.height / 2 });
    try {
      await expect(screen.getByText('記録', { exact: true }).first()).toBeVisible({ timeout: 3_000 });
    } catch {
      // A tap that lands while the list settles can be swallowed; the same row
      // is still the intended destination.
      const retry = await row.boundingBox();
      if (!retry) throw new Error('sample row has no frame');
      await screen.tapAt({ x: retry.x + retry.width / 2, y: retry.y + retry.height / 2 });
    }
    await expect(screen.getByText('記録', { exact: true }).first()).toBeVisible();
    await expect(screen.getByText(title + '（サンプル）', { exact: true }).last()).toBeVisible();
    if (action === '準備しています') await expect(screen.getByTestId('ai.waitingStatus')).toBeVisible();
    else if (action) await expect(screen.getByRole('button', { name: action, exact: true })).toBeVisible();
    await app.screenshot('screen-review-state-' + title.slice(0, 2));
    if (title === '02 要約前') {
      await tapControl(screen.getByRole('button', { name: '文字起こし', exact: true }));
      await expect(screen.getByText(/次のリリースでは、録音を始めるまでの迷い/).first()).toBeVisible();
      await app.screenshot('screen-review-transcript');
      await tapControl(screen.getByRole('button', { name: 'ノート', exact: true }));
      await expect(screen.getByText(/画面確認用の架空データです。音声ファイルは含みません/).first()).toBeVisible();
    }
    await tapControl(screen.getByTestId('BackButton'));
  }
  await scrollToControl(screen, original);
  await expect(original).toBeVisible();
  // The journal's sample entry stays readable in the archive after its tab left.
  await tapControl(screen, screen.getByLabel('メニュー').first());
  await tapControl(screen.getByTestId('sidebar.settings'));
  const data = screen.getByTestId('settings.category.data');
  await scrollToControl(screen, data);
  await tapControl(data);
  const journalRow = screen.getByRole('button', { name: /^保管された記録/ });
  await scrollToControl(screen, journalRow);
  await tapControl(screen, journalRow);
  const journalEntry = screen.getByText(/08 要約失敗（サンプル）/).first();
  await scrollToControl(screen, journalEntry);
  await expect(journalEntry).toBeVisible();
  await app.screenshot('screen-review-journal-archive');
  await tapControl(screen.getByTestId('BackButton'));
  await tapControl(screen.getByTestId('BackButton'));
  await tapControl(screen.getByRole('button', { name: '閉じる', exact: true }));

  await tapTab(screen, 'プロジェクト');
  await tapControl(screen.getByRole('button', { name: /^画面確認（サンプル）、/ }));
  await expect(screen.getByTestId('folder.workspace.sections')).toBeVisible();
  await expect(screen.getByRole('button', { name: '概要', exact: true, selected: true })).toBeVisible();
  await selectFolderSection(screen, 'ファイル');
  await expect(screen.getByRole('button', { name: /^01 文字起こし前（サンプル）、/ })).toBeVisible();
  await app.screenshot('screen-review-folder-files');
  await tapControl(screen.getByRole('button', { name: 'チャット', exact: true }));
  await expect(screen.getByRole('button', { name: 'チャット', exact: true, selected: true })).toBeVisible();
  await tapControl(screen.getByRole('button', { name: 'ファイル', exact: true }));
  await expect(screen.getByRole('button', { name: /^01 文字起こし前（サンプル）、/ })).toBeVisible();
});
