# Monochrome Rollback

## Code

The migration is on `design/monochrome-identity`, based on `79d389b7`.

```sh
# Review the branch
git switch design/monochrome-identity
git log --oneline 79d389b7..HEAD

# Return to the pre-migration app without rewriting history
git switch main
git reset --hard 79d389b7   # only if main must be restored; prefer revert on a branch

# Or inspect the backup directly
git switch backup/pre-monochrome-brand
```

For a reviewed rollback on a shared branch, revert the monochrome commits
instead of resetting history:

```sh
git revert --no-commit b706a0a4 4bf69707 12fb5f94 78eaa28c ed580eb4
git commit -m "Revert the monochrome brand migration"
```

## Tag

`pre-monochrome-brand-20261212` points at `79d389b7`.

## Assets and data

- The migration changes no database schema, user data, Keychain item, Bundle ID
  or App Group.
- Old brand assets remain recoverable from the backup branch/tag and Git history.
  They are no longer bundled in the app.
- To restore the old app icon and launch assets, check out
  `backup/pre-monochrome-brand` and copy:
  - `App/Assets.xcassets/AppIcon.appiconset/`
  - `App/Assets.xcassets/MemoraSymbol.imageset/`
  - `App/Assets.xcassets/MemoraArtwork01…08.imageset/`
  - `App/Assets.xcassets/MemoraPlayfulSymbol*.imageset/`
- The old `MemoraBrandAssemblyMark`, `MemoraBrandMotionData`,
  `MemoraBrandMotionPlayer` and `MemoraLegacyBrandTokens` files are also in the
  backup branch.
- No push force, destructive reset or publication is part of the migration.

## Preview

After rolling back, rebuild and refresh the Bitrig preview:

```sh
bitrig preview -platform iOS
```
