# The installation steps are in INSTALLING.md, and every pointer names that file

## Status

Accepted. Replaces two sentences of ADR-0025: that the README's note says to follow `AGENTS.md` in the clone, and that the installer's next steps point an agent at `AGENTS.md`. The rest of that record stands.

**Related:** ADR-0025

## Context

Since 5.0.0 the installation steps stand in `INSTALLING.md`. The section of `AGENTS.md` that had them is two sentences and a link. An agent that followed the README's note, the setup prompt or the installer's closing text read a file about changing the kit, to find that link in it.

Options:

- **Keep the pointers.** One more file to read on every install, and two of its three jobs have nothing to do with an install.
- **Move the steps back into `AGENTS.md`.** That file loads in every session of somebody who works on the kit.
- **Name the file that has the steps.**

## Decision

The README's note, `starter-kit/README.md`, `SETUP-PROMPT.md` and the installer's next steps will name `INSTALLING.md`. `AGENTS.md` keeps its section with the link, for an agent that starts in the clone and for links from outside.

## Consequences

**Easier.** One file less between the request and the steps.

**Harder.** Whoever moves the steps again has four places to change.
