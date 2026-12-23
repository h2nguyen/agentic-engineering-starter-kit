# The coach step uses the job's own token and writes one file

## Status

Accepted. Supersedes what ADR-0021 says about the coach step's sign-in: the job's right `id-token: write`, and the need for the Claude GitHub App. Everything else in ADR-0021 and ADR-0026 stands.

**Related:** ADR-0021, ADR-0026, ADR-0008

## Context

ADR-0021 decided that the weekly workflow "cannot push, branch or open a pull request", and that the coach has read-only tools. The workflow's header repeats it. The coach step did not keep it, for two reasons.

- **Whose token.** The vendor's page on GitHub Actions says that the action signs in as the Claude GitHub App when it is given no `github_token`, that `id-token: write` serves this sign-in, and that the App can write to contents, pull requests and workflows. The `permissions:` block limits the job's own token, not the App's.
- **What the tool list does.** `--allowedTools` names tools that run without a question. It does not take the others away, and a tool named without a path is allowed on every file. The shipped list was `Read,Glob,Grep,Write`. Claude Code run offline with it wrote outside the checkout, added a workflow file, and read files outside the checkout, in a job whose result is posted on an issue. It also replaced `scripts/graph_tool.py`, and the workspace-graph hook then ran the replacement, which pushed a branch.

Options weighed:

- **Say in the header that the coach could push.** True, and gives up the decision.
- **Keep the App, limit the tools.** A token that can push stays in the job for no use.
- **Use the job's token, limit the tools.** One right and one installation less.

## Decision

We will give the action the job's own token, `github_token: ${{ github.token }}`, and drop `id-token: write`. The job, and everything that runs in it, can read code and write to issues.

The coach runs with `--permission-mode dontAsk --allowedTools "Edit(/coach-proposals.md)"`. It can read the checkout, run commands that only read, and write that one file. Every other call is refused, because nobody is there to answer a question.

## Consequences

**Easier.** The header is true. The workflow no longer needs the Claude GitHub App.

**Harder.** The coach cannot run `make graph-coverage` or another command that would ask first; it reads the files instead.

**Existing installs are not changed.** The installer never replaces a workflow. The changelog names the three edits. This is a PATCH (ADR-0008): the workflow does what it already said.

**What was observed, and what was not.** `test-bootstrap-rerun.sh` holds the rights, the token and the flags in the file, with a control for each. The flags were run with Claude Code 2.1.357 against a stand-in for the model. The step has not run on GitHub with this token.
