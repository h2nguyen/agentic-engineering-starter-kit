# Shared Append-Only Registries — gotchas in full, and the rule at length

The on-demand companion to the shared-registries rule. The rule lists each of
these in one line; this file carries the reasoning and the mechanics. It is
**not** loaded into every session — open it when a registry merge misbehaves,
when a gate's message points here, before changing the merge configuration, or
to bring [files a repository already has](#adopting-in-a-repository-that-already-has-these-files)
under this layout.

## Gotchas

### Union merge without a downstream gate is worse than no configuration

`merge=union` keeps both sides of a conflicting hunk instead of raising a
conflict. It removes the loud failure and leaves the quiet one — two branches
rewording the same line yield both wordings, and a duplicate identifier merges
cleanly with nothing raised. Ship it only where something downstream can still
see the damage. Here that is the drift check: a mangled generated file stops
matching its fragments, and CI says so. Remove the drift check and the union
entries in `.gitattributes` have to go with it.

The drift check compares what the artifact **says** — the same entries with
the same content, in any order — not its bytes. A union merge keeps both
branches' generated blocks in whichever order they arrived and drops the blank
line between them; that is not drift, and failing on it would demand a
regenerate commit after every concurrent merge, which is most of the friction
this layout exists to remove. Real corruption still fails: a changed body, a
missing entry, the same identifier twice with two bodies.

### Where union merge stops being safe

Git refines a conflict by diffing the two sides against each other and keeping
whatever they have in common. Two concurrently added entries that share **two
or more consecutive identical lines** are therefore interleaved — each keeps
its unique lines, the shared run appears once, and both entries are wrong. No
merge attribute prevents this. Three things contain it:

- every rendered entry ends with a line unique to it, and every changelog
  category is preceded by a stable anchor, so the common case has no shared
  run to find;
- the `check` gate refuses unfilled template placeholders, which is the usual
  way two entries acquire identical adjacent lines;
- the drift check catches the rest — loudly, never silently — and one
  regenerate restores the artifact.

So the guarantee is precise, wherever git merges on a machine: a concurrent merge
is never a *conflict* and never *silent*. In the common case it is also green with
nothing to do; in the rare case above it costs one `make registry-generate` commit.

### The hosting platform decides without `merge=union`

A hosting platform decides by itself whether a pull request can be merged, and
GitHub does so without `merge=union`. Two open pull requests that each add an entry
under the same heading then conflict there as soon as the first one is merged. The
entries are not at stake, they are files of their own; the conflict lies in the file
assembled from them, and nothing in it has to be decided. On the branch:

```bash
git fetch origin && git merge origin/main   # your default branch; union keeps both sides
make registry-generate                      # commit what it changes
make lint && git push
```

This comes back with every pull request that is merged before yours.

**A changelog need not have this conflict.** With `"assemble": "at-release"` in
`registries.json`, a pull request carries its fragment and leaves `CHANGELOG.md`
alone, so no two of them change it. `[Unreleased]` says where the entries wait, and
`registry_tool.py release` writes them into the new version's section. A project
that is new to this layout starts with the setting. One that was set up before it
existed adds the line to its changelog's entry and runs `make registry-generate`
once; the pull requests open at that time conflict there one last time.

The price: between two releases, `CHANGELOG.md` does not say what is new, and
without a release nothing ever writes it down there. A project that has no releases
can

- name one by its date, whenever the readers of the file should see what is new:
  `./scripts/python.sh scripts/registry_tool.py release --registry changelog --version 2026-08-29`;
- or delete the line and run `make registry-generate`: the file then holds every
  entry at any time, and on such a platform the merge above comes back.

A knowledge base has no release, so there the merge above is the answer.

### A release moves the anchor other branches are appending to

Promoting `[Unreleased]` into a version section relocates the heading concurrent
branches were writing under. Under a plain text merge their bullet lands in a
section that has moved, and nothing fails. Promotion here consumes the fragment
*files*, so a branch that added one in parallel still holds its own file, and its
bullet is in the next release. Under `merge=union` the merge can also leave a copy
of that bullet — or a generated-region marker — inside the new release section;
regenerating cannot repair what lies outside the region, so the drift check fails
on it and names the line to delete. Never hand-edit a released section otherwise:
errata go into a new fragment.

### Assert the shape before asserting uniqueness

`ISSUE-7`, `ISSUE-07` and `ISSUE-007` are one identifier to a reader and three
to a check that only compares numbers. A width variant walks straight past a
uniqueness test and lands a duplicate that reads as unique. The shape assertion
has to run first or the uniqueness assertion buys nothing.

### Key the duplicate allowlist on the filename pair, not the identifier

An allowlist entry naming only the number reads as "this number is exempt", and
would let a *third* file join a legacy pair unnoticed — the exact drift the gate
exists to catch. Name both files, so the exemption says what it means.

### A Makefile target is not a CI step

A check that is chained into `make lint` but not into a workflow step does not
run. Where CI enumerates sub-targets one at a time, the two lists drift apart
one pull request at a time and nothing reports it: the checks still pass
locally, the rule files still describe the conventions as enforced, and a gate
that quietly stopped running is discovered only by the bug it should have
caught. Have CI invoke the aggregate target, or run `check-ci-lint-coverage.sh`
to catch the divergence. It counts only what a workflow really runs: the
`run:` of a step, read as shell, in a workflow a push or pull request triggers,
not switched off with `if: false`, in the repository root and not as `make -n`.
A target named in a comment, an `echo`, a step name or another directory's
Makefile covers nothing. A rules file claiming mechanical enforcement is only
as true as the workflow step behind it.

### A CI step is not a CI run

The coverage check reads the workflow files in the checkout. It cannot see
the hosting platform, so a workflow that is right on disk and has never
completed a run passes it on every lint. That happened: every run of a
repository's lint workflow ended within seconds, before its first step — a
billing stop — while the coverage check printed `OK` and four pull requests
were merged on a default branch that required no check. Each stage has its
own evidence: the Makefile says a check is chained, the workflow file says a
step invokes it, and only a completed run says it ran. Look at one on the
first pull request, and make the lint check a required status check on the
default branch, so that a pull request no run has checked cannot be merged.
Remember what starts a run: a workflow that triggers on pull requests and on
pushes to the default branch does nothing when a feature branch is pushed.

### Custom merge drivers do not travel with the repository

`merge=union` is built into git and needs nothing in any clone. A **custom**
driver named in `.gitattributes` needs `git config merge.<name>.driver` in
every clone, and when that is missing git falls back **silently** — the
repository looks configured and is not. The same applies to hooks: a hook
directory that is committed does nothing until `core.hooksPath` points at it.
Anything requiring per-clone setup ships with its bootstrap **and** a check that
verifies the setup actually took effect.

### Do not "simplify" the fragments back into one file

The indirection looks like ceremony from inside a single pull request, because
from there the shared file works fine. It stops working the moment a second
branch is open. Read this rule before proposing the collapse.

## The rule at length

**A shared append-only registry is authored as one file per entry, never as
appended lines in a shared file.**

A file is a shared append-only registry when both hold:

1. many pull requests **append** to it,
2. at a **fixed anchor** (the end of the file, or a heading that is always
   there).

An **allocated identifier** (the next free number) makes it worse: two entries
then collide without a conflict.

Known instances: changelogs, debugging and incident knowledge bases, decision
records, translation bundles, message-code catalogues, entity registries. If a
file in this project matches the two tests above, it belongs to this rule
even when it is not named here.

Entries live in a fragment directory beside the artifact; a generator assembles
them; CI checks that the committed artifact still matches its fragments.

### Why — the constraint that ranks every option

> A merge conflict costs thirty seconds. **A duplicate identifier is permanent,
> because the identifier is a citation target.**

Rank every proposal against that sentence rather than against how annoying the
conflict is. Shared registries have three failure modes and only one of them is
loud:

| Failure | How it shows up | Cost |
|---|---|---|
| **Conflict** | git refuses the merge, someone resolves it | seconds, and it is *self-reporting* |
| **Duplicate identifier** | two branches both take the next free number; the merge is **clean**; nothing fails | permanent once anything cites it |
| **Silent loss** | a bullet or entry is dropped by a merge | no test fails; nobody notices a number that is not there |

The second and third are why this rule is mechanical rather than advisory. A
convention that depends on remembering to check cannot prevent a failure whose
defining property is that nobody looks.

Contention also scales with how the project works, not with how big it is. One
person opening one pull request a week meets this once a month; five agents
opening five pull requests in an afternoon meet it constantly. The cost of the
fragment layout is fixed; the cost of not having it grows with parallelism.

### The three tiers

| Tier | Mechanism | Property | When |
|---|---|---|---|
| **Eliminate** | one file per entry + generator; identifiers derived from the filename | the conflict and the collision **cannot occur** where git merges on a machine | the default — everything below is a fallback |
| **Automate** | `merge=union` in `.gitattributes` **+ a gate that can still see the damage** | the conflict resolves unattended; corruption is caught downstream | registries not migrated yet |
| **Delegate** | an agent resolves the conflict mid-merge | non-deterministic, unauditable, and it fires at the worst possible moment | escalation only, never routine |

Deterministic allocation beats intelligent repair. An agent resolving two
colliding entries **cannot safely renumber either of them**, because it cannot
see which identifiers are already cited in rule files, decision records, code
comments and test names — and a citation that silently stops resolving is worse
than the conflict it replaced. Tools are the right layer for anything that must
come out the same way every time.

### Choosing the granularity

The layout says *files, not line ranges*. It does not say how much goes in a
file, and that is a separate decision worth making deliberately.

**Pick the smallest unit that is still a unit of meaning.** For a changelog
that is one file per **change**, with a `## <category>` heading for each
category it touches — not one file per bullet. A file holding a single line
carries no meaning on its own, multiplies for no benefit, and turns one change
that spans three categories into three near-empty files. For a debugging
knowledge base the unit is the **entry**, because each entry is already a
document and its identifier is cited from elsewhere.

The guarantee is unaffected either way: what makes concurrent authorship safe
is that two branches write two different **paths**, and that holds whether a
file carries one bullet or six.

### Identifier schemes

Declared in `registries.json`; both are supported and the choice is per project.

- **`slug`** (default) — `ISSUE-2026-08-29-cache-warms-before-config`. The date
  and slug come from the author, so no allocator exists and no collision is
  possible. Longer, and it does not let you count entries at a glance.
- **`numeric`** — `ISSUE-042`. Short and familiar. The allocator reads only the
  local checkout, so parallel branches **will** be handed the same number: here
  the uniqueness gate is not a safety net, it is the mechanism. Set `id_width`
  to the exact digit count in use. A file named by date in a numbered registry
  is refused: at width 4 its year would read as the number.

**Never renumber an identifier that is already on the default branch.** When
the gate reports a collision, rename the fragment that has *not* landed yet. If
both have landed and both are cited, record the pair in
`.registry-id-duplicate-allowlist` and move on — that is what the file is for.

### The fields of `registries.json`

One object per registry, under `registries`:

| Field | Says | If it is left out |
|---|---|---|
| `name` | what `--registry` takes | an error |
| `kind` | `entries`: files assembled into one artifact, each under its identifier. `changelog`: bullets under categories. `documents`: files that stay on their own, such as decision records | `entries` |
| `fragments` | the directory that holds one file per entry | an error |
| `output` | the assembled artifact; `documents` have none | nothing is assembled |
| `id_prefix` | what every identifier begins with, such as `ISSUE` | **no typed link can cite an entry**, and adding it later changes every identifier: set it before the first entry |
| `id_scheme`, `id_width` | `slug` or `numeric`, and the exact number of digits | the value at the top of the file |
| `filename_prefix` | what every file name begins with and no identifier shows, such as `adr-` | no prefix |
| `required_fields`, `required_headings` | the `**Field:**` labels, or the `## ` headings, each entry must have | nothing is required |
| `categories` | the headings a changelog accepts | the six of Keep a Changelog |
| `assemble` | for a changelog, `at-release`: its entries wait in their files until [the release assembles them](#the-hosting-platform-decides-without-mergeunion). `init` declares a new project's like that | `always`: the file holds them at any time |
| `comment` | how the marker lines of the generated region are written: `html`, `hash` or `slash` | `html` |

At the top of the file, `regen_command` and `rule_pointer` are what the gates'
messages tell the reader to run and to read, and `graph.nodes` says where rules,
skills, agents and scripts live when that is not where the kit puts them.

## Adopting in a repository that already has these files

Infer, then adopt, then verify — never impose:

1. `./scripts/python.sh scripts/registry_tool.py init` writes `registries.json` **from what is on disk**. An
   `adr-tools` directory of `0001-title.md` files is declared numeric, width 4,
   no prefix; a knowledge base of `ISSUE-042` entries is declared numeric with
   its identifiers frozen. Existing records are never renamed to fit a
   convention; the convention is written to fit the records.
2. `./scripts/python.sh scripts/registry_tool.py adopt --registry <name>` moves each existing artifact's
   entries into fragments, losslessly, and installs the generated region.
   Released changelog sections are left exactly as they are.
3. Chain the gates into the **existing** lint target — `include registry.mk`
   plus the gate names on the `lint` line — then confirm they are reached:
   `make -n lint | grep check-registry`. An installed gate the umbrella target
   never runs is green and checks nothing; `check-ci-lint-coverage.sh` reports
   that state instead of tolerating it.

AsciiDoc artifacts are outside the generator's grammar. Declare them out of
the layout (delete the registry from `registries.json`) rather than adopting
them halfway.
