# The coach returns its proposals

## Fixed

- The `agent-coach` ends its run with its proposals, and the main conversation asks for the approval. Its instructions told it to ask you with `AskUserQuestion`, a tool Claude Code gives to no subagent. You get this by upgrade step 2.
- The guide no longer calls `Read, Grep, Glob, Bash` read-only tools: `Bash` can change files. The reviewer template tells a reviewer not to, and says what to do where it must be impossible.
