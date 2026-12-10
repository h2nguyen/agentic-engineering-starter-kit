# Verify agent entry points and recognize linked workspaces

## Fixed

- The first install stops for existing symlinked rules and skill directories and names them for review.
- **Breaking:** `make constitution` requires the recorded tool's entry point. On Agents, Cursor and Copilot it checks that file's rule index. Move any rule links previously supplied only by another file into the active entry point. Copilot installs now generate links relative to `.github/`. In existing Copilot instructions, change rule link destinations from `docs/agent-rules/…` to `../docs/agent-rules/…`.
