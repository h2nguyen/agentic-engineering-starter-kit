---
name: registry-conflict-triage
description: >
  Resolve a merge conflict or a duplicate-identifier failure in a shared
  append-only registry — changelog, debugging knowledge base, decision records,
  translation bundles, message-code catalogues. Use when a merge or rebase
  conflicts in one of those files, when GitHub says that a pull request conflicts
  there, when CI reports a duplicate identifier or a registry drift failure, or
  when asked to "fix the changelog conflict" or "sort out the KB merge".
  Escalation only: prefer registry-entry for authoring.
---

# Registry Conflict Triage

## The prohibition, first

**Never renumber or rename an identifier that is already on the default
branch.** Not to resolve a conflict, not to tidy a sequence, not when it looks
obviously wrong.

Identifiers are citation targets. Rule files, decision records, source
comments, test names and other registry entries refer to them by name, and
those citations live in places a conflict resolution does not look. Renaming one
breaks every citation pointing at it — and most of them *silently*: the link
gate resolves the ones written as typed links, and nothing resolves a source
comment, a test name or a sentence. That is strictly worse than the conflict it
was meant to fix.

When two entries genuinely collide and both have already landed: record the
pair in `.registry-id-duplicate-allowlist`, keyed on both filenames, and leave
both entries alone.

If resolving a conflict seems to require renumbering something already merged,
that is the signal to stop and hand it back, not to proceed carefully.

## Phase 1 — Classify before touching anything

```bash
git status --short                       # which files, and how they conflicted
./scripts/python.sh scripts/registry_tool.py check   # which identifiers are duplicated
./scripts/python.sh scripts/registry_tool.py generate --check   # what drifted, and how
```

| What you see | What it means | Where to go |
|---|---|---|
| Conflict in a **generated artifact** (`CHANGELOG.md`, the assembled KB) | noise inside the generated region, which is derived; the released sections of a changelog lie outside it and are not | Phase 2 |
| The **hosting platform** reports a conflict in one of these files, and git here reports none | it decides without `merge=union`, as GitHub does | Phase 2, its last part |
| A clean merge, and the drift check names a line in a **released section** | union merge put a parallel branch's bullet into the section a release had just closed | Do what the message says for the case you have: delete the line, or keep it and reword the new entry. Then `make registry-generate` |
| The drift check says `BEFORE YOU REGENERATE` and names lines **in no file under …** | somebody typed an entry into the generated region, or a fragment changed | Move what was typed into a fragment (`registry_tool.py new`), then `make registry-generate`, which deletes those lines |
| Conflict in a **fragment file** | two branches edited the same entry | Phase 3 |
| **Duplicate identifier**, and one of the two entries is not on the default branch yet | an allocator handed both branches the same number | Phase 3 |
| **Duplicate identifier**, both sides already on the default branch | too late to prevent; both may be cited | Phase 4 |
| Add/add conflict on the **same fragment path** | two branches wrote the same entry independently | Phase 3 |
| **Modify/delete** on a changelog fragment | one branch edited a bullet that a concurrent release already promoted and consumed | Phase 3 |

## Phase 2 — Conflicts in generated artifacts

Do not hand-resolve the generated region. It is derived from the fragments, so
its correct content is whatever the generator produces from the merged fragment
set. The generator rebuilds nothing outside it: a released section that is
missing from the side you start from stays missing. So start from the side
with every release:

```bash
git show :2:CHANGELOG.md | grep '^## '    # the releases --ours has
git show :3:CHANGELOG.md | grep '^## '    # the releases --theirs has
git checkout --ours CHANGELOG.md          # or --theirs, if that side has more
make registry-generate
git add CHANGELOG.md
```

Go by the two lists, not by the names: in a rebase, `--ours` is the branch you
rebase onto. Where each side has a release the other lacks, start from one and
copy the other's section in, unchanged. An assembled knowledge base has no
such sections; either side will do.

Then confirm nothing was lost. The drift check proves that the region matches
the fragments. It cannot see a release that is gone, so compare the headings
with the two lists once more:

```bash
grep '^## ' CHANGELOG.md
make lint
```

If a fragment is missing after the merge, recover it from its branch. Never
retype a lost entry from memory of the diff.

**A conflict only the hosting platform sees.** Merge the default branch into the
branch of the pull request here, where union resolves it:

```bash
git fetch origin && git merge origin/main   # your default branch
make registry-generate                      # commit what it changes
make lint && git push
```

It comes back with the next pull request that is merged before this one. Is the
file the changelog, and has `registries.json` no `"assemble": "at-release"` for
it? Then tell the user about that setting, which ends the conflict
(`docs/rule-reference/shared-registries.md`).

## Phase 3 — Conflicts where content is genuinely at stake

**Two branches edited the same fragment.** Both wordings are authored content.
Merge them by hand if they are compatible; if they contradict, do not pick —
say which two readings are in tension and hand it back. This is one of the few
places where an agent guessing is more expensive than an agent stopping.

**Duplicate identifier, one of the two not landed yet.** Rename that one, on its
own branch. What cites it was written on that branch as well, so look there
first (`main` stands for your default branch):

```bash
git diff origin/main...HEAD -- . ':!docs/DEBUGGING-KNOWLEDGE-BASE.md' | grep '^+.*ISSUE-007'
```

Change every citation it shows together with the name. A citation that is on
the default branch already means the other entry: leave it. Then:

```bash
git mv docs/DEBUGGING-KNOWLEDGE-BASE.d/007-mine.md \
       docs/DEBUGGING-KNOWLEDGE-BASE.d/008-mine.md
make registry-generate && make lint
```

**Modify/delete: an edit to a bullet the release already shipped.** The
fragment is gone because its bullet now lives in a released section, which is
immutable. Do not restore the fragment — that would ship the bullet twice.
Take the deletion, and if the edit still matters, record it as an erratum in a
new fragment, the mechanism the versioning rule prescribes:

```bash
git rm changelog.d/2026-08-20-the-feature.md
./scripts/python.sh scripts/registry_tool.py new --registry changelog --title "Erratum for 1.5.0"
```

**Same fragment path from both branches.** Two independent write-ups of one
event. Keep the fuller one, fold anything the other adds into it, and delete
the duplicate — content merged, not one side discarded unread.

## Phase 4 — Both already landed

Nothing can be renamed. Record the pair and move on:

```bash
echo "docs/adr/095-first-decision.md docs/adr/095-second-decision.md  # both cited since <merge>" \
  >> .registry-id-duplicate-allowlist
```

Both filenames, never the bare number — a number-keyed line reads as "this
number is exempt" and would let a third file join the pair unnoticed. And the
reason after the `#`: nobody will ever fix this pair, so the line has to say why.

Then say plainly that a duplicate reached the default branch, and that the
identifier is now ambiguous in every future citation. That is a signal about the
allocation scheme, not a housekeeping detail: it is the argument for moving the
registry to the slug scheme, where the collision cannot happen.

## Phase 5 — Close the loop

After any resolution beyond Phase 2's mechanical regeneration:

1. `make lint` passes.
2. Every entry present before the merge is still present after it — count the
   fragments, do not eyeball the artifact — and so is every released section.
3. If the conflict was caused by something the gates did not catch, that is a
   knowledge-base entry and possibly a new check. Recurrence is the signal.

## Failure modes

- **Resolving by picking one side of a generated file.** Whichever side you
  pick, the region is stale; regenerate it. And the side that predates a release
  drops the release, with every gate green.
- **Renumbering to make a sequence look tidy.** See the prohibition.
- **Retyping a lost entry from the diff.** Recover the file from its branch.
- **Treating a duplicate-identifier failure as a formatting complaint.** It is
  the one failure this whole pattern exists to prevent, and it is permanent
  once cited.

## Links

**Related:** RULE:shared-registries, RULE:versioning-and-changelog, SCRIPT:registry_tool.py

**Hands off to:** HUMAN — when a resolution would mean renumbering something already merged, or two edits of one fragment contradict
