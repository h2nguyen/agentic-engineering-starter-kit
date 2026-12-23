# Shared Append-Only Registry Rules

For every file that many pull requests append to: changelogs, debugging and
incident knowledge bases, decision records, translation bundles, message-code
catalogues, entity registries.

This is the short form. The rule at length, each gotcha with its reasoning, and
the steps for bringing an existing changelog or knowledge base under this
layout are in `docs/rule-reference/shared-registries.md`, read on demand.

## The Rule

**A shared append-only registry is authored as one file per entry, never as
appended lines in a shared file.** Entries live in a fragment directory beside
the artifact; a generator assembles them; CI checks that the committed artifact
still matches its fragments.

```bash
./scripts/python.sh scripts/registry_tool.py new --registry <name> --title "..."
make registry-generate
```

`make registry-list` prints the registries this project declares, where their
fragments live and what their identifiers look like.

A file is a shared append-only registry when many pull requests **append** to it
at a **fixed anchor**: the end of the file, or a heading that is always there.
If a file in this project is one, it belongs to this rule even when it is not
named here.

## Why — the constraint that ranks every option

> A merge conflict costs thirty seconds. **A duplicate identifier is permanent,
> because the identifier is a citation target.**

| What two parallel branches do to one shared file | How it shows up | Cost |
|---|---|---|
| **Conflict** | git refuses the merge, someone resolves it | seconds, and it is *self-reporting* |
| **Duplicate identifier** — both take the next free number | the merge is **clean**; nothing fails | permanent once anything cites it |
| **Silent loss** — a merge drops a bullet or an entry | nothing fails; nobody notices a number that is not there | the entry |

The second and third are why this rule is mechanical rather than advisory: a
convention that depends on remembering to check cannot prevent a failure whose
defining property is that nobody looks.

## Canonical Example

```text
// WRONG — a bullet appended at a fixed anchor.
// Every concurrent pull request inserts at this same line, so every
// concurrent pair conflicts. Not sometimes: always.
CHANGELOG.md
  ## [Unreleased]
  ### Added
  - Export endpoint for the account ledger.     <- both branches insert here

// WRONG — an identifier allocated by reading the current tree.
// Two branches both see 177 as the highest and both write 178. The merge is
// clean. The duplicate is discovered months later, by which time both are cited.
docs/DEBUGGING-KNOWLEDGE-BASE.md
  ## ISSUE-178: ...                             <- from one branch
  ## ISSUE-178: ...                             <- from the other

// CORRECT — one file per entry; the path carries the identifier.
// Two branches add two different paths, which git merges without being asked,
// and neither branch had to ask what the next free number was.
changelog.d/2026-08-29-ledger-export.md
docs/DEBUGGING-KNOWLEDGE-BASE.d/2026-08-29-cache-warms-before-config.md
```

**One file holds the smallest unit that is still a unit of meaning**: for a
changelog the *change*, with a `## <category>` heading for each category it
touches, not one file per bullet; for a knowledge base the entry.

## Identifier schemes

Declared in `registries.json`; the choice is per project.

- **`slug`** (default) — `ISSUE-2026-08-29-cache-warms-before-config`. The date and
  slug come from the author, so no collision is possible.
- **`numeric`** — `ISSUE-042`. The allocator reads only the local checkout, so
  parallel branches **will** be handed the same number: the uniqueness gate is not
  a safety net here, it is the mechanism.

**Never renumber an identifier that is already on the default branch.** When the
gate reports a collision, rename the fragment that has *not* landed yet. If both
have landed and both are cited, record the pair, with the reason, in
`.registry-id-duplicate-allowlist`.

## Gotchas

- **Union merge without a downstream gate is worse than no configuration.** The
  drift check is what makes it safe, and the two ship or go together.
- **A hosting platform may merge without `merge=union`; GitHub does.** The second of two
  open pull requests with an entry then conflicts in the assembled file. Merge the
  default branch into it, run `make registry-generate`, push. A changelog declared with
  `"assemble": "at-release"` is spared: only a release writes into it.
- **Where union merge stops being safe.** Two concurrent entries sharing two or more
  consecutive identical lines are interleaved; the drift check says so and one
  `make registry-generate` restores them.
- **A release moves the anchor other branches are appending to.** A parallel bullet
  keeps its file and belongs to the next one. A merge can leave a copy in the released
  section: do what the drift check says about that line, and edit nothing else there.
- **Assert the shape before asserting uniqueness.** `ISSUE-7` and `ISSUE-007` are one
  identifier to a reader and two to a number comparison.
- **Key the duplicate allowlist on the filename pair, not the identifier.**
- **A Makefile target is not a CI step.** Have CI call the aggregate target.
- **A CI step is not a CI run.** Look at a completed run before trusting a check as
  enforced, and make the lint check a required status check on the default branch.
- **Custom merge drivers do not travel with the repository.** Whatever each clone has
  to set up ships with a check that the setup took effect.
- **Do not "simplify" the fragments back into one file.** It works until a second
  branch is open.

## PR Checklist

- [ ] Every registry entry in this PR is a new file under a fragment directory,
      committed with the artifact that `make registry-generate` rebuilt from it?
- [ ] `make lint` passes locally — drift check, identifier gate, shape check?
- [ ] No identifier renamed that was already on the default branch?
- [ ] A new registry is declared in `registries.json`, with its fragment directory and
      its generated region in the artifact, and its paths are in this file's
      `paths:` header where it has one?
- [ ] An existing artifact was brought in with
      `./scripts/python.sh scripts/registry_tool.py adopt --registry <name>`, not by
      moving entries by hand?
