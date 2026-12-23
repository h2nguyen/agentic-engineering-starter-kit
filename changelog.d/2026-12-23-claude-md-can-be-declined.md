# CLAUDE.md can be declined

## Fixed

- On Claude Code a project can leave `CLAUDE.md` out, by listing it in `.starter-kit-declined`, and keep `AGENTS.md` as its one constitution: Claude Code reads that file where there is no `CLAUDE.md`. `make constitution` failed there with "CLAUDE.md cannot be read". You get this by upgrade step 2.
- `.starter-kit-declined` holds for a file or a folder inside the `semver` and the `ai-engineering-workspace-audit` skill. The installer asked the list about the skill's folder only, and copied what was listed in it without a word.
- `.starter-kit-declined` holds for `.gitattributes` and `registries.json` as well. The installer appended its block to the one, and wrote the other, although they were listed.
- The installer no longer asks you to connect a gate that `.starter-kit-declined` keeps out. The line it gave ran a script that is not there, and `make lint` failed.
- A project can go without a knowledge base: list its two paths in `.starter-kit-declined` and delete its registry from `registries.json`, as `make lint` now tells you. Up to 5.0.0 the shape gate failed there, and with the gate taken off the lint line the coverage gate did. You get this by upgrade step 2.
