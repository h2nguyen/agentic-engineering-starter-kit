# A second session stays out of your commits

## Added

- On Claude Code the installer adds `.claude/.gitignore`. It keeps the git worktrees that Claude Code makes under `.claude/worktrees/`, and one person's `settings.local.json`, out of a commit. Without it, `git add -A` beside a `claude --worktree` session commits that checkout as a repository inside yours. You get the file by upgrade step 1. Where you have a `.claude/.gitignore`, the installer prints the line it lacks.
- The guide says how to run several sessions at once: each in a git worktree of its own (§ 3.11).
