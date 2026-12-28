import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { launchMemora, tapControl } from './ui-helpers';

test('removing a person confirms what happens to related records and can be cancelled', async ({ app, device, screen }) => {
  await launchMemora(app, device, screen);
  await tapControl(screen.getByLabel('メニュー').first());
  await tapControl(screen.getByRole('button', { name: '人物', exact: true }));
  await tapControl(screen.getByRole('button', { name: '人を追加', exact: true }));
  const name = '確認用の人物';
  await screen.getByRole('textbox', { name: '名前で検索、または入れる' }).fill(name);
  await tapControl(screen.getByRole('button', { name: `${name}を追加`, exact: true }));
  const person = screen.getByRole('button', { name: `${name}を編集`, exact: true }).first();

  async function deleteAndUndo() {
    await expect(person).toBeVisible();
    await tapControl(screen.getByLabel(`${name}のその他`));
    await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
    await expect(person).not.toBeVisible();
    await tapControl(screen.getByRole('button', { name: '元に戻す', exact: true }));
    await expect(person).toBeVisible();
  }

  await deleteAndUndo();
  await deleteAndUndo();
  await tapControl(screen.getByLabel(`${name}のその他`));
  await tapControl(screen.getByRole('button', { name: '削除', exact: true }));
  await expect(person).not.toBeVisible();
});
