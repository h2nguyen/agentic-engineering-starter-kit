# Documentation Rules

Documentation is a **first-class deliverable**: every feature, fix, and
architectural decision updates its documentation in the same PR — not "later".
The author of the change is the only one who knows what to write, and the
knowledge decays within days.

These are project-agnostic defaults; add project-specific doc locations to the
table as the project grows. The formats, and the reasoning behind each section,
are in `docs/rule-reference/documentation.md`, read on demand.

**Related:** RULE:comments-and-annotations, RULE:shared-registries, RULE:versioning-and-changelog, SCRIPT:feedback_tool.py

## What to update when

| Change | Update, in the same PR |
|---|---|
| New feature | Feature doc (or README section) + CHANGELOG bullet, as a fragment file |
| Behaviour or API change | The affected doc + CHANGELOG bullet |
| Bug whose first explanation was wrong, whose cause was not where the symptom was, or whose first fix did not hold | Debugging-KB entry + CHANGELOG `Fixed` bullet — both as fragment files |
| Architectural decision (affects multiple files or future choices) | New decision record — an ADR, or what this project keeps in its place (see below) |
| New convention agents must follow | Rule file, started from `docs/agent-templates/_rule-template.md` — the imperative and its why, a WRONG/CORRECT pair, a litmus test, and a `Related:` line citing the incident or decision behind it — + constitution index line. Check a new or changed rule in a fresh session, with the request that went wrong: a session that is already running may keep the rules it started with |
| Documented rule violated anyway | Check script, started from `docs/agent-templates/check-convention.sh.template` — its header names the rule (`# Enforces: RULE:<name>`) — chained into the lint target. Then name the new rule or script on the `Related:` line of the incident that prompted it |
| Same workflow walked through twice, or the same review comment on a second PR | Skill (or playbook) from `_skill-template.md`, reviewer agent (or review checklist) from `_agent-template.md`, both in `docs/agent-templates/` |
| Renaming, deleting or rewriting a rule, skill, agent, command or script | Every artifact that cites it — `make graph-impact NODE=<KIND:name>` lists them |
| A person corrects what a rule, skill, agent or command made you do, and the correction applies next time | An `Agent-Feedback:` line naming that artifact — [below](#feedback-to-an-agent) |

## Decision rationale lives in ADRs, not in code comments

An inline annotation states a constraint the work cannot show — one line, plus a
pointer to the durable home:

| Rationale | Home |
|---|---|
| Architectural or cross-cutting decision | Decision record |
| Feature, content or UX rationale | Feature or design documentation |
| Pattern that later work must follow | Rule file |
| Investigation, root cause | Knowledge-base entry |
| Review context of this one change | Pull-request description |
| What an operator will observe | One changelog bullet |

Shipped source — templates, styles, i18n bundles, anything that reaches a user's
browser or a release artifact — carries no decision narrative, third-party or
competitor references, or ticket-number stories at all. What an annotation may
look like is in `comments-and-annotations.md`.

## ADR format (Michael Nygard)

One file per decision. The command names it by the convention that
`registries.json` declares and writes the four headings:

```bash
./scripts/python.sh scripts/registry_tool.py new --registry adr --title "..."
```

- **Status**, **Context** (value-neutral; the rejected options, one line and its
  trade-off each), **Decision** ("We will …"), **Consequences** (good and bad alike).
- Accepted ADRs are immutable; changing course means a new ADR that supersedes the
  old one by identifier.
- **Never renumber an ADR that is already on the default branch** — its identifier
  is cited, and a citation that is not a typed link breaks silently.
- **No `adr` registry** (`make registry-list` shows it) means this project records
  its decisions somewhere else: the constitution says where and in what form, and
  the rationale goes to that record, not into the artifact.

## Typed links

A rule that came from an incident, a script that enforces a rule, a skill that
hands work to a reviewer: each is a dependency between two files, and one
written only as prose ("see the testing rule") breaks silently when the other
file is renamed. Write it as a **typed link** — a line that names the other
artifact by a stable token — and `make lint` checks that every token still
names something.

| Line | Says | Names |
|---|---|---|
| `**Related:**` | this artifact cites that one | any artifact |
| `**Enforces:**` | this script or reviewer holds that rule | the rule — or the decision record or document that states it |
| `**Hands off to:**` | who or what runs next | a skill, an agent, a command, a script, or `HUMAN` |

Tokens are `RULE:<name>`, `SKILL:<name>`, `AGENT:<name>`, `COMMAND:<name>`,
`SCRIPT:<file name>`, `DOC:<name>`, and the identifiers of knowledge-base
entries and decision records. The name is the file's name without its extension
(a skill's is its directory, a script keeps the extension). In a script the
same lines are comments in the header block.

```text
WRONG   — nothing can check this, and nothing finds the script from the rule
# Enforces: the migration naming convention, see the database rule

CORRECT — the gate resolves RULE:database; the rule's impact lists this script
# Enforces: RULE:database § Migration names — one migration per file
```

**Before renaming, deleting or rewriting** a rule, skill, agent, command or
script, ask what cites it, and change every citer in the same pull request:

```bash
make graph-impact NODE=RULE:<name>   # what cites this, with file:line
make graph-links                     # every typed link resolves (part of make lint)
```

## Feedback to an agent

A correction made in a chat session ends with the session. When a person
corrects your output and the correction would hold next time, offer to put it
in the commit message of the fix — what they said, not your reading of it:

```text
Agent-Feedback: SKILL:registry-entry — typed the date by hand; the tool derives it, so a typed date drifts from the filename
```

One point per line, `Agent-Feedback:` at its start, then the artifact's
typed-link token, then what went wrong **and why**. The line counts under its
commit's author: where you commit as a bot, it goes into the person's own
review comment instead. `make agent-feedback` collects the lines.

## PR checklist

- [ ] Every behaviour change in this PR has its doc updated in this PR?
- [ ] Any bug that misled its first diagnosis got its knowledge-base entry?
- [ ] Any cross-file design choice got a decision record — not a long comment?
- [ ] Anything renamed or deleted: every citer changed in this PR, and
      `make graph-links` green?
- [ ] Does every check script and reviewer agent added in this PR carry an
      `Enforces` line naming its rule?
- [ ] No decision narrative or third-party references in shipped source?
