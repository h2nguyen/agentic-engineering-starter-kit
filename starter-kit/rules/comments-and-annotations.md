# Comments and Annotations Rules

For every inline note that is not the work itself: a code comment, a margin note
in a document, a cell note in a spreadsheet, a comment line in a prompt or
config file, a speaker note, a struck-through-but-kept passage. It decides
whether the note should exist, how short it has to be, and where its rationale
lives.

This is the short form. The rule at length, worked examples, anti-patterns and
the tables are in `docs/rule-reference/comments-and-annotations.md`, read on
demand: open it before adding, shortening or reviewing an annotation whose
shape you are unsure of.

**Related:** RULE:working-principles, RULE:documentation, RULE:shared-registries

## The Rule

**Front matter stays. Narration goes. What survives gets short.**

1. **Front matter is untouched by this rule.** What your domain uses to describe a
   unit's purpose and interface stays mandatory: doc comments on public code, a
   document's purpose paragraph, a data dictionary, the description block of a
   prompt, skill or agent. This rule governs annotations *inside the body*.
2. **Fix the body first.** An inline annotation usually says that the body is not
   clear enough. Before adding one, go down this ladder:
   1. **Rename.** Does an intention-revealing name, heading or step title make it
      redundant?
   2. **Extract.** Would a named step, section or helper turn the block into a unit
      that describes itself?
   3. **Restructure.** Would a precondition stated first, an early exit or a defined
      term remove the confusion?
   4. **Compress.** If it still earns its place, cut it to one line plus a pointer.
3. **What survives states a constraint or the WHY** that the body cannot show, never
   what the next line does. A fragment, not prose. One line is the target, three
   lines the hard ceiling. Where a durable home exists, it is a pointer to it, not
   a summary of it.

Annotations are not forbidden, and **deleting them is never the goal**; a body
that carries its own meaning is.

```text
// WRONG — decision narrative at the call site
// We evaluated three retry libraries and chose X because Y's maintainer ...
// (12 more lines)

// CORRECT — constraint + pointer
// Retries must be idempotent — see <DECISION-RECORD-ID>
```

The documentation rule says which home each kind of rationale has.
`project-annotations.md`, beside this file, says what `<DECISION-RECORD-ID>`,
`<KB-ENTRY-ID>`, `<TICKET-ID>` and `<tool-or-gate>` are in this project.

**A TODO without a tracking id is not allowed**, in new work or on a skipped
test. The id is what turns "someone should" into "someone will".

## Audience litmus

Read the annotation as a member of the audience would: View Source on a
customer's browser, a forwarded spreadsheet, a shared deck. It moves to its
home, and leaves a one-line pointer at most, when it

- could be quoted back at us out of context,
- names a competitor, a peer product or an industry segment,
- narrates a decision the reader cannot verify from the surrounding work,
- claims compliance or safety ("no personal data is logged here"), which controls
  and evidence prove and a note does not, or
- tells the story of a ticket or a review. The bare id in a TODO or a pointer is
  not a story.

Commit messages and pull-request descriptions may carry the reasons for a
decision. Name the behaviour there too, not the company that also has it.

## Protected shapes

**Before deleting any annotation that looks like a marker, grep your tooling,
templates and CI configuration for its token.** If something reads it, it is
not a comment; it is configuration. Never remove or shorten:

- the kit's own: `BEGIN GENERATED` / `END GENERATED` and `category:` comments,
  knowledge-base field labels, `Related:` / `Enforces:` / `Hands off to:` lines,
  `>>> starter-kit registries >>>` blocks, the `# reason` after an allowlist
  entry, the headings of a decision record;
- a linter's or test runner's: `noqa`, `eslint-disable`, `GIVEN` / `WHEN` / `THEN`;
- legal text, citations, alt text, classification tags, ordering headers on
  migrations, and blocks marked "do not remove";
- what `project-annotations.md` lists.

## Scope: no sweeps

- **Artifacts you touch only.** Existing narration is a legacy cohort, not a defect
  to hunt: mention it in the change description, do not delete it.
- **A written rule outranks the surrounding material.** Read the rule before
  imitating the file you have open.
- **A request to "remove all comments from this module" is declined**: it strips
  markers and constraints along with the narration.

There is no gate for this rule, deliberately: no linter can tell a constraint
from narration. Do not build one that counts annotations.

## PR Checklist

- [ ] Could no rename, extraction or restructuring have removed each new annotation?
- [ ] Is every survivor one line (three at most), a constraint or WHY, and a pointer
      wherever a durable home exists?
- [ ] Are protected shapes intact, and no annotation deleted that the task did not
      require?
- [ ] No step narration, banner or kept-but-disabled content?
- [ ] Is what the audience can read free of decision narrative, vendor names,
      ticket stories and compliance claims?
- [ ] Does every TODO carry a tracking id, and is front matter present where the
      domain requires it?
