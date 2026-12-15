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

   A Claude Code session can push `main` but not tags, so the owner runs the tag push. See "State of the repository" below.

3. Install or upgrade a repository from the tag:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File tools/install.ps1 -Target C:\Dev\MyGame -Ref gdt-vX.Y.Z
   ```

## Rollback

- **One repository:** re-run the installer with the previous tag (`-Ref gdt-v<previous>`), or `git revert` the commit that upgraded it. The vendored files are committed in the game repository, so nothing else changes.
- **A bad release:** tag a fixed patch release. Never move or delete a published tag.
- **Reporting only:** set `enabled: false` (`install.ps1 -Disable`) in a repository, or `GDT_DISABLE=1` on a machine.

## State of the repository

- `main` was created from the completed M002 work (commit `c5e14dc`), as the owner approved on 2026-12-15. Later commits on `main` are documentation and test tooling only.
- Release `gdt-v0.2.0` is commit `c5e14dc90e3759a17bb2f386be1f193af420e3f6`, and GameDevTrackerTest was installed from it. Claude Code sessions can't push tags, create releases or change repository settings (the session's GitHub proxy refuses them). **Two owner steps are pending:**
  1. Publish the tag. In any clone of GameDevTracker:

     ```bash
     git fetch origin
     git tag -a gdt-v0.2.0 c5e14dc90e3759a17bb2f386be1f193af420e3f6 -m "GDT 0.2.0 (protocol v2, M002 architecture hardening)"
     git push origin gdt-v0.2.0
     ```

     Alternatively, use GitHub → Releases → Draft a new release → tag `gdt-v0.2.0` → target: *Recent commits* → `c5e14dc`. Don't target the tip of `main`.
  2. Make `main` the default branch: GitHub → Settings → General → Default branch → switch to `main` → Update.
- The earlier session branches are kept unchanged:
  - `claude/ecstatic-einstein-crgstl` for M001, currently the default branch;
  - `claude/elegant-babbage-x0xyzq` for the review;
  - `claude/quirky-keller-vxl7x8` for M002 and M003.
