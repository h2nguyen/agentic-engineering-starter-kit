# 2026-12-11 — applying the workspace audit findings

Baseline `main@5c301de`. The kit is applied by reference under ADR-0022.

| Area | Change | Evidence |
|---|---|---|
| First install | Recognize linked rules and skill directories during the existing-workspace check. | Both fixtures previously installed files. Both now stop with a clean target repository. |
| Agent entry points | Check the Claude import here and the recorded tool's entry point in installed projects. Generate Copilot rule links relative to the instructions file. | Acceptance tests cover a missing import, an import shown as an example, a missing entry point and rules linked only from another tool's file. |
| Workspace graph | Include the project's own annotations alongside the shipped rules. | A broken typed link in the project's rule now fails the same check as a broken link in a shipped rule. |
| Initial context | Move the installation procedure to `INSTALLING.md`. Keep routing and the explicit target-path instruction in `AGENTS.md`. | The procedure's body is byte-identical. The entry point went from 223 lines to 92, reducing the static Claude starting context from 1,114 lines to 983. |
