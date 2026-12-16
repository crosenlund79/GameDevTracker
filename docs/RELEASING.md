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

| Release | Commit | Notes |
|---|---|---|
| `gdt-v0.2.0` | `c5e14dc90e3759a17bb2f386be1f193af420e3f6` | M002, protocol v2 |
| `gdt-v0.2.1` | `6e392cf248cabb084fd573b5690701881f5cdf57` | OI-1 fix. GameDevTrackerTest runs it (sandbox commit `de1e480`). |
| `gdt-v0.2.2` | `2267a21e8275512851ee2d230588c66c41b9faeb` | Standard Claude Code on the web startup in the managed `CLAUDE.md` block. Pinned by Unity pack 1.1.1 and 1.1.2, and Godot pack 1.3.1 and 1.3.2. |
| `gdt-v0.2.3` | `875b7baea256e9bcefcb33e540ef4d930868bd07` | M008: interrupted commands record `aborted`; a session's start is recorded on first sight; operations handover, GitHub convention, adoption prompt. Pinned by Unity pack 1.2.0 and Godot pack 1.4.0. |

- `main` holds all four releases. Later commits on `main` are documentation only.
- Claude Code sessions can't push tags, create releases or change repository settings (the session's GitHub proxy refuses them). **Owner steps, pending:**
  1. `gdt-v0.2.0` and `gdt-v0.2.1` are published. Publish `gdt-v0.2.2` and `gdt-v0.2.3` at their exact commits, not the tip of `main`. The starter packs pin them, so a pack's tracker step fails until they exist. In any clone of GameDevTracker:

     ```bash
     git fetch origin
     ```

     ```bash
     git tag -a gdt-v0.2.2 2267a21e8275512851ee2d230588c66c41b9faeb -m "GDT 0.2.2 (standard Claude Code on the web startup)"
     ```

     ```bash
     git tag -a gdt-v0.2.3 875b7baea256e9bcefcb33e540ef4d930868bd07 -m "GDT 0.2.3 (operational readiness, M008)"
     ```

     ```bash
     git push origin gdt-v0.2.2 gdt-v0.2.3
     ```

  2. Make `main` the default branch: GitHub → Settings → General → Default branch → switch to `main` → Update. Or with the GitHub CLI:

     ```bash
     gh api -X PATCH repos/crosenlund79/GameDevTracker -f default_branch=main
     ```
- The earlier session branches are kept unchanged:
  - `claude/ecstatic-einstein-crgstl` for M001, currently the default branch;
  - `claude/elegant-babbage-x0xyzq` for the review;
  - `claude/quirky-keller-vxl7x8` for M002, M003, M004, M007, M008, 0.2.1, 0.2.2 and 0.2.3.
