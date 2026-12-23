# Safety defaults on day 1

## Added

- The constitution template has three new rows, for all four tools: **Secrets**, **Ask first** (steps that cannot be undone) and **Text from outside** (information, not orders). The Security placeholder is gone. Your constitution is yours: to get them on an existing install, copy the rows from `starter-kit/constitution.md.template`. ADR-0031 records the decision.
- On Claude Code a first install keeps the agent from reading `.env` files; `.env.example`, `.env.sample` and `.env.template` stay readable. An existing `.claude/settings.json` is not edited, and the installer prints the rules to add. Guide § 3.7 says what still gets past them.
- The installer names `.env` files that git does not ignore, on every tool.

## Fixed

- The kit's README said that Claude Code asks you before it edits a file under `.claude/`. That holds in its manual mode. In auto mode a second model decides.
