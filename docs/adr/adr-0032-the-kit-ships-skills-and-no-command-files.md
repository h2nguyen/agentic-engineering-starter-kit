# The kit ships skills and no command files

## Status

Accepted

## Context

The kit had two files for slash commands, both for Claude Code only. One was
the command `/ai-engineering-workspace-audit`, which `--with-meta` installed
beside the skill of the same name. The other was a template for new commands,
installed on day 1. The guide advised a command that only points to a skill.

Claude Code has since merged commands into skills. A skill is called as
`/<name>` itself. Its documentation calls a file in `.claude/commands/` the
older format, which still works, and says that the skill runs where both have
one name. We recorded what the tool sends (Claude Code 2.1.357): with both
files installed, the text of the command was not in the request, and the text
of the skill was. With the command file deleted, the request had the same
skill text and the same argument.

Options:

- **Keep both and mark them as the older form.** The smallest change. The
  kit then installs a file that nobody reads, and a template for a form we
  advise against.
- **Keep only the template.** A newcomer's first own workflow would still
  start in the older form.
- **Ship neither.** One workflow is one file. What an older kit installed
  stays where it is.

## Decision

We will ship no command file and no template for one. The guide says that a
skill is the slash command, and how to write a skill that only a person can
start.

An existing install keeps its files. `kit-status.sh` lists them as retired,
the upgrade steps say that the audit command can be deleted, and the link gate
still reads `COMMAND:` links to files in `.claude/commands/`.

## Consequences

**Easier.** There is one place for a workflow, and it is the same on all four
tools.

**Harder.** Someone who wants a command file has no template from us. The
tool's documentation describes the format.

**Trigger to revisit.** Claude Code gives command files something that a skill
cannot do.

**Related:** ADR-0005, ADR-0027, SKILL:ai-engineering-workspace-audit
