# What a change through the shell brings

## Fixed

- The documentation rule's reference, `starter-kit/README.md`, the `rule-load-check` skill and the installer's closing text now say when a rule with a `paths:` header loads on Claude Code, and when the workspace-graph hook speaks: when the agent uses the tool's own Read, Edit or Write, or `cat` or `head` on a single file (for the hook: Edit or Write only). A file changed through the shell, with `sed -i` for instance, brings neither. The rule's line in the constitution is what the agent has then. Nothing in how the rules load has changed.
