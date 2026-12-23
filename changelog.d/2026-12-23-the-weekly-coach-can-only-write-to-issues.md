# The weekly coach can only read code and write to issues

## Security

- The weekly workflow that `--with-coach-schedule` installs promises that it can read code and write to issues, and nothing else. Its coach step could do more: it signed in as the Claude GitHub App, which can push, and the coach could write any file and read files outside the checkout. The step now uses the job's own token, and the coach may write one file, `coach-proposals.md`. The workflow no longer needs the Claude GitHub App. **If you have this workflow, your copy stays as it is until you change it.** Three edits in `.github/workflows/agent-feedback.yml`: delete the line `id-token: write`; add `github_token: ${{ github.token }}` under `with:` in the step "Coach proposals"; under `claude_args: |` put the two lines `--permission-mode dontAsk` and `--allowedTools "Edit(/coach-proposals.md)"` in place of the old one. ADR-0033 has the reasons.

## Fixed

- `--with-coach-schedule` brings the coach's file, `.claude/agents/agent-coach.md`, on Claude Code. Without `--with-meta` it was missing, and the job skipped the coach's proposals whatever secret you had set. On the other tools the job posts the digest alone, and the installer and the documents now say so. The workflow's header says when the coach's action refuses a scheduled run: after a bot committed the file.
