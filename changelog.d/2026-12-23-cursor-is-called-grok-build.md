# Cursor is called Grok Build

## Changed

- The installer, its instructions and the guide say that Cursor has been called Grok Build since 30 November 2026. The name for `--tool` stays `cursor`, and the desktop app reads the same places as before. Its Terminal UI looks for a project's skills in `.grok/skills/`: the installer's closing text and the README have the command that links them there.
- A first install also stops where a project has rules, skills or subagents of its own in `.grok/`, and the workspace audit looks there too. A repository that has the kit is never stopped, so no upgrade is affected.
