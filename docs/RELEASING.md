# Releasing GameDevTracker

Distribution is pinned. Game repositories vendor the reporter from a **release tag** `gdt-vX.Y.Z` on `main`, and the installer refuses anything else unless `-AllowUntagged` is given (sandbox only).

## Versioning

- `VERSION`, `$GDT_VERSION` in `gdt/gdt.ps1` and `GDT_VERSION` in `gdt/gdt.sh` always match.
- **Patch** (`0.2.x`): fixes with no change to records or commands.
- **Minor** (`0.x.0`): behaviour or protocol additions that readers can ignore.
- **Schema id** (`.../2` → `/3`): breaking record changes only.
- Update [CHANGELOG.md](../CHANGELOG.md), [ROADMAP.md](ROADMAP.md) and [VERIFICATION.md](VERIFICATION.md) in the same change.

## Release steps

1. On the working branch, all offline suites pass:

   ```bash
   bash tools/test-offline.sh
   bash tools/test-offline.sh ps1
   bash tools/test-install.sh
   ```

   Plus one live smoke test (`tools/smoke-test.sh` or `tools/smoke-test.ps1`).

2. Merge the working branch into `main`, then tag and push:

   ```bash
   git checkout main && git merge --ff-only <working-branch>
   git tag -a gdt-vX.Y.Z -m "GDT X.Y.Z"
   git push origin main gdt-vX.Y.Z
   ```

3. Install or upgrade a repository from the tag:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -Ref gdt-vX.Y.Z
   ```

## Rollback

- **One repository:** re-run the installer with the previous tag (`-Ref gdt-v<previous>`), or `git revert` the commit that upgraded it. The vendored files are committed in the game repository, so nothing else changes.
- **A bad release:** tag a fixed patch release. Never move or delete a published tag.
- **Reporting only:** set `enabled: false` (`install.ps1 -Disable`) in a repository, or `GDT_DISABLE=1` on a machine.

## State of the repository (2026-12-15)

`main` was created from the completed M002 branch and made the default branch, and `gdt-v0.2.0` is its first release tag (approved by the owner). Earlier session branches (`claude/ecstatic-einstein-crgstl` for M001, `claude/elegant-babbage-x0xyzq` for the review, `claude/quirky-keller-vxl7x8` for M002) are kept unchanged.
