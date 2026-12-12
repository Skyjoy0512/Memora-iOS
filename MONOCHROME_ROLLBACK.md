# Monochrome Rollback

## Code

```sh
git switch main
git reset --hard 79d389b7   # only if main must be restored; prefer revert on a branch
# or
git switch backup/pre-monochrome-brand
```

For a reviewed rollback, revert the monochrome commits on the work branch instead of resetting shared history.

## Tag

`pre-monochrome-brand-20261212`

## Assets and data

- The migration changes no database schema, user data, Keychain item, Bundle ID or App Group.
- Old brand assets remain recoverable from the backup branch/tag and Git history.
- Restore the app icon and launch assets from `backup/pre-monochrome-brand` if the new icon is rejected.
