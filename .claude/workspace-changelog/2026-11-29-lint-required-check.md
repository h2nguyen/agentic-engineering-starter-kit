# 2026-11-29 — full audit, continued (lint as a required status check)

**Mode:** full. **Baseline:** `main@de21175`. **Branch:** `docs/workspace-lint-required`.
**Kit:** applied by reference from this checkout's `starter-kit/`, not installed (ADR-0022).

Follows `2026-11-29-release-4-1-1.md`. That file stands as it was written; what changed since is here.

## Headline result

`lint` is a required status check on `main`, closing the follow-up the 4.1.1 file confirmed open. It is the repository ruleset "main: lint required" (id `28315676`), active, and `main`'s effective rules list it.

## Changes applied

| # | Where | Change | Ladder rung | Ledger items |
|---|---|---|---|---|
| 1 | Repository settings, not a commit | Ruleset on the default branch with one rule, `required_status_checks`: context `lint`, from GitHub Actions only (integration 15368). No bypass actors. Branches need not be up to date with `main` | — | — |

The pull request that adds this file is the first merged under the rule.

## Deliberately NOT changed (with reasons)

- **No bypass, administrators included.** A merge whose `lint` has not passed is what the check is for; a bypass is added in the ruleset when one is needed, and is visible there.
- **Up to date with `main` not required.** One pull request is open at a time here, so a stale base is rare, and requiring it would make every merge on `main` re-run the others.
- **Classic branch protection not used.** A ruleset does the same and can be read without administrator rights (`gh api repos/<owner>/<repo>/rules/branches/main`).
- **The `lint` workflow** — unchanged: it runs on every pull request with no path filter, so no pull request waits for a check that never starts.

## Follow-ups

- Carried over, unchanged: the feedback loop has not turned; the coach's subscription path has not run on GitHub; the upgrade steps are run by a test on the Claude Code layout only; `kit-upgrade-notice.yml` has not run anywhere.
