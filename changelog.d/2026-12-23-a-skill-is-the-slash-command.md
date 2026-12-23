# A skill is the slash command

## Changed

- `--with-meta` no longer installs `.claude/commands/ai-engineering-workspace-audit.md`, and the template `docs/agent-templates/_command-template.md` is gone. On Claude Code a skill is called as `/<name>` itself, and where a command file has the same name nobody reads the file: `/ai-engineering-workspace-audit` works as before. The guide (§ 3.6) says how to write a skill that only a person can start. In an existing install `kit-status.sh` lists the file as retired, and you can delete it (upgrade step 2). Command files of your own keep working (ADR-0032).
