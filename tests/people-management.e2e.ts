import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl } from './ui-helpers';

test('removing a person confirms what happens to related records and can be cancelled', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name: '人物', exact: true }));
  await tapControl(screen.getByRole('button', { name: '人を追加', exact: true }));
  const name = '確認用の人物';
  await tapControl(screen, screen.getByRole('textbox', { name: '名前で検索、または入れる' })).catch(() => {});
  await screen.getByRole('textbox', { name: '名前で検索、または入れる' }).fill(name);
  await tapControl(screen.getByRole('button', { name: `${name}を追加`, exact: true }));
  const person = screen.getByRole('button', { name: `${name}を編集`, exact: true }).first();
  const confirmDialog = () => screen.getByText('この人物を削除しますか？', { exact: true });
  const alertDelete = () => screen.getByRole('button', { name: '削除', exact: true }).last();
  const alertCancel = () => screen.getByRole('button', { name: 'やめる', exact: true }).last();

  // The first tap opens the explanation; cancelling keeps the person.
  await expect(person).toBeVisible();
  await tapControl(screen.getByLabel(`${name}のその他`));
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await expect(confirmDialog()).toBeVisible();
  await expect(screen.getByText(/記録に付いた参加者の関連付けを削除します/)).toBeVisible();
  await tapControl(alertCancel());
  await expect(confirmDialog()).not.toBeVisible();
  await expect(person).toBeVisible();

  // Deleting inside the people sheet keeps the undo toast above the sheet,
  // tappable, and restores the person without closing the sheet.
  async function deleteAndUndo() {
    await expect(person).toBeVisible();
    await tapControl(screen.getByLabel(`${name}のその他`));
    await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
    await expect(confirmDialog()).toBeVisible();
    await tapControl(alertDelete());
    // Tap the sheet-level undo offer promptly, before its short lifetime ends.
    const undo = screen.getByRole('button', { name: '元に戻す', exact: true });
    await tapControl(undo);
    await expect(undo).not.toBeVisible();
    await expect(confirmDialog()).not.toBeVisible();
    await expect(person).toBeVisible();
  }

  await deleteAndUndo();
  await deleteAndUndo();
  await tapControl(screen.getByLabel(`${name}のその他`));
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await expect(confirmDialog()).toBeVisible();
  await tapControl(alertDelete());
  await expect(person).not.toBeVisible();
});
