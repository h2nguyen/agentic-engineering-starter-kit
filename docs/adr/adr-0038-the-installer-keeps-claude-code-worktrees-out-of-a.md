# The installer keeps Claude Code's worktrees out of a commit

## Status

Accepted

**Related:** ADR-0008, ADR-0014, ADR-0022, ADR-0025

## Context

Claude Code puts the checkout of a second session into `.claude/worktrees/` of the project. Git does not ignore that place. `git add -A` in the main checkout then stages it as a repository inside the project, and nobody else can check it out. Git prints a warning, and no gate fails. The first sign of the problem is the broken commit itself, so there is no earlier signal to wait for.

Options:

- **Edit the project's `.gitignore`.** The installer never changes a file that is there.
- **Print the line.** Somebody then has to act on it before the first worktree.
- **Add a check.** On by default it can fail what passed before, which is a MAJOR change (ADR-0008), and it speaks when the worktree is there already.
- **Install a `.claude/.gitignore`.** One more file, in a directory that is Claude Code's.

## Decision

On Claude Code the installer will add `.claude/.gitignore` where there is none. It ignores `/worktrees/` and `/settings.local.json`, one person's settings. Where there is one it stays as it is, and the installer prints the line to add when git does not ignore `.claude/worktrees/`. The file is the project's, and `kit-status.sh` does not compare it. On the other three tools the installer adds nothing.

## Consequences

**Easier.** A second session no longer gets into a commit of the first.

**Harder.** One more file in an install. An existing install gets it with upgrade step 1; a project that does not want it lists it in `.starter-kit-declined`.

**Not covered.** A worktree elsewhere inside the project, and the places other tools use for theirs.
