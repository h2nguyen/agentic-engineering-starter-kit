# What every session loads has a budget as a whole

## Status

Accepted

**Related:** ADR-0003, ADR-0005, ADR-0017, ADR-0018, RULE:comments-and-annotations, RULE:documentation, RULE:shared-registries, RULE:versioning-and-changelog

## Context

ADR-0005 moved the worked examples of two rules out of what a session loads and put a ceiling of 250 lines on every rule file. Each file has kept to it. Nobody looked at the sum.

What a default install of 5.0.0 on Claude Code loads before the first question:

| | Lines | Words | Bytes |
|---|---|---|---|
| Constitution, four rules, `project-annotations.md` | 770 | 6,688 | 43,834 |
| The same with `shared-registries.md`, which arrives with the first changelog entry | 966 | 8,300 | 54,045 |

A subagent loads the same again. The vendor asks for under 200 lines per instruction file, and says that a rule file without a `paths:` header is loaded at launch like `CLAUDE.md`. On the other three tools the constitution alone is loaded and an agent opens a rule itself, where length decides whether it reads to the end.

The comments rule stood at 248 of its 250 lines. ADR-0005 had left it above the target on purpose: what remained was the rule itself, and cutting further would have split a coherent topic.

Most of the text is reasoning: why a rule is as it is, said well and at length. A reader needs it once, or in a dispute. A session needs the directive, and pays for the rest again every time.

Options:

- **Bind more rules to file patterns by default.** ADR-0018 weighed it. The installer does not know where a project's source is, and a guess that misses is a rule that never loads.
- **Move only illustrations, as ADR-0005 did.** What is left to move brings 770 lines to 632, and the directives stay buried in their reasoning.
- **Shorten the rules and drop the rest.** The shortest, and the reasoning is gone: an adopter who disputes a line finds no answer.
- **A short form that loads, and the long form in the reference.** Nothing is lost. The same directive then stands in two files, which can drift.

## Decision

We will give the rules a short form that every session loads, and keep the long form, word for word, in the rule's on-demand reference.

- It applies to `comments-and-annotations`, `documentation`, `shared-registries` and `versioning-and-changelog`. `working-principles` is short enough as it is.
- The short form carries every directive, the tables a reader acts on, the WRONG/CORRECT pair and the checklist. It names the reference near the top. Where the two seem to differ, the rule file holds.
- The routing of rationale to its home moves from the comments rule to the documentation rule, which is loaded in every session under every load class.
- `check-rule-budget.sh` holds the constitution template and all shipped rules, `project-annotations.md` included, to 700 lines together. The ceiling of 250 for one file stays.

ADR-0005 stays in force. "The move is verbatim: no line is summarised away" still holds: the long form stands in the reference.

## Consequences

**Easier.** The default session loads 547 lines and 4,938 words where it loaded 770 and 6,688. The rules in it are a third shorter; the constitution has fewer lines and more words, because each rule's line in it is complete now (ADR-0029). A project's own rules get that room. A rule that grows shows up in this repository's build even when it is within its own ceiling.

**Harder.** A changed directive is changed in two places, and nothing checks that both were. A maintainer who edits a rule has to open its reference.

**Not claimed.** That agents follow the short form better was not measured. What was measured is what a session pays.

**An adopter** gets it with upgrade step 3, which compares the rules and the references. Whoever edited a rule merges by hand, as before.

**Trigger to revisit.** If the two texts are found saying different things more than once, the long form is cut down to what the short one does not say.
