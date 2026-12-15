# GitHub development convention (mandatory)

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
