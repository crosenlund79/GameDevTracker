# GitHub development convention (mandatory) and Dev Center conventions

Canonical rule for every FrogBox game repository, owner decision M008 (2026-12-15). Both starter packs carry it in their Claude guidelines. A game without a pack gets the short form below in its `CLAUDE.md` (see [ADOPTION.md](ADOPTION.md)). It applies on every machine and in Claude Code on the web.

## Rule

1. **Never start development outside a GitHub-connected repository.** The work happens in a clone whose `origin` is the game's GitHub repository. With no such clone, stop and ask before changing anything.
2. **Check before changing files.** Do this once at the start of a commission, before the first edit. Verify:
   - the repository's identity;
   - the active branch;
   - the working tree (local changes);
   - whether the branch is in sync with its remote.
3. **Behind, ahead or diverged:**
   - **behind:** fast-forward (`git merge --ff-only @{u}`). Git refuses rather than overwrite local changes; if it refuses, stop and ask.
   - **ahead:** fine; the work is pushed at the end.
   - **diverged:** stop and ask. Never rebase, merge or reset on your own to resolve it.
   - **no upstream:** say so; the first push sets it (`git push -u origin <branch>`).
4. **Never overwrite local work, force-push or silently resolve divergence.** No `reset --hard`, `checkout -- <path>`, `clean`, `push --force`, or history rewriting, and no deleting branches or tags without the owner's approval.
5. **Commit and push completed commissions**, to the working branch, unless the owner says otherwise. Merges to `main`, releases and tags still need the owner's approval (pack guidelines).

## The check (one command)

```bash
git remote get-url origin && git fetch -q origin && git status -sb
```

The first line of `git status -sb` shows all of it: `## <branch>...origin/<branch> [ahead N, behind M]`, followed by local changes. No `[...]` means in sync. If there is no `...origin/<branch>`, the branch has no upstream. A failing first command means there is no GitHub remote. The check costs one tool call. Don't repeat it during the commission unless the owner says the remote changed.

## Short form for CLAUDE.md

Copy this block into a game's `CLAUDE.md` when it has no starter pack:

```markdown
## GitHub workflow (mandatory)
- Work only in a clone of this game's GitHub repository; if `origin` is missing or not on GitHub, stop and ask.
- Before the first edit of a commission run `git remote get-url origin && git fetch -q origin && git status -sb` once.
  Behind: `git merge --ff-only @{u}` (if git refuses because of local changes, stop and ask). Ahead: fine.
  Diverged or unexpected branch: stop and ask.
- Never overwrite or discard local work, force-push, rewrite history or silently resolve divergence.
- When the commission is complete, commit and push the working branch unless told otherwise.
```

## Claude Code on the web

The platform clones the repository and assigns the working branch, so rule 1 holds by construction. The check still applies: it shows whether the assigned branch already exists remotely with newer commits. Push to the assigned branch.

## Dev Center conventions (M012)

Three lightweight conventions let the private FrogBox Dev Center show what is being built and what comes next, without any owner maintenance. Claude keeps them up to date during ordinary development. Existing games adopt them when they are next worked on: no bulk retrofit, and never a commission of its own.

1. **Commission headline.** At the start of every commission, after the GitHub check, set the session's headline to the commission id and title only, for example `M008 - Gunships and aerial combat`, `U003 - Living city improvements` or `Steam demo preparation`:
   `bash .claude/gdt/gdt.sh headline "M008 - Gunships and aerial combat"`.
   - It needs GameDevTracker 0.2.4+ in the repository (the managed `CLAUDE.md` block carries the instruction).
   - The reporter encrypts it for the Dev Center: only ciphertext is published ([PROTOCOL](PROTOCOL.md#session-record)). It belongs to one session, so concurrent commissions stay apart.
   - Never put details, prompts, paths or secrets in it. Best-effort: never retry or debug it.
2. **Roadmap.** `docs/MILESTONES.md` (or `docs/ROADMAP.md`) is the authoritative roadmap. The Dev Center reads two sections at each synchronisation and shows the next three entries in the expanded project view:
   - `## Current`: the active milestone as `### M008 - Title`, with a `- Status: Approved` or `- Status: In progress` line;
   - `## Planned`: the next milestones in order, one per line, `- M009 - Title`.

   Add or reorder `## Planned` entries only when the owner has named the milestones (approved or announced). Never invent future milestones; an empty or missing `## Planned` section is fine and simply shows nothing. Move entries to Current and History as they progress.
3. **Artwork** (optional). Two images in `.frogbox/`:
   - `.frogbox/icon.png`: a square game icon (`.png`, `.jpg` or `.webp`, at most 1 MB; 256 x 256 px is plenty);
   - `.frogbox/gameplay.jpg`: one real gameplay screenshot (`.jpg`, `.png` or `.webp`, at most 3 MB; about 1280 x 720 px).

   Use existing artwork: copy an icon or a screenshot the project already has, or one the owner provides, or one taken during a commission that already runs the game. Never launch an engine only to capture a screenshot, and never generate or mock up a "gameplay" image. Without artwork the Dev Center shows a placeholder. Images of private repositories are served only to the signed-in owner.

### Short form for CLAUDE.md

```markdown
## Dev Center (lightweight, keep current during normal work)
- Commission headline: once per commission, after the GitHub check: `bash .claude/gdt/gdt.sh headline "<id> - <title>"` (needs GameDevTracker 0.2.4+; id and title only).
- Roadmap: `docs/MILESTONES.md` keeps `## Current` (`### M008 - Title` + `- Status: ...`) and `## Planned` (`- M009 - Title`, owner-named milestones only, never invented).
- Artwork (optional): `.frogbox/icon.png` (square, <= 1 MB) and `.frogbox/gameplay.jpg` (a real screenshot, <= 3 MB) from existing material only; never launch the engine just for a screenshot.
```
