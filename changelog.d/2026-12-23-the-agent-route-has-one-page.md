# The agent route has one page

## Changed

- An agent that is asked to apply the kit is sent straight to `INSTALLING.md`. Before, it went through `AGENTS.md`, whose section only pointed on.
- `INSTALLING.md` asks about the two weekly workflows in the report at the end, not before the first run. By then the user has seen what was installed, and a yes is one more run of the installer.

## Fixed

- In a project without any commit, `INSTALLING.md` has the agent make the default branch first. The work branch took its place, and the pull request had nothing to go into.
- The setup prompt's Harmonize track no longer runs the registry tool before the step in which the installer brings it. What changes files that exist now stands after the approval.
