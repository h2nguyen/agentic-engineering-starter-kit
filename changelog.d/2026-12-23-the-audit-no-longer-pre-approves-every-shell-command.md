# The audit no longer pre-approves every shell command

## Security

- The `ai-engineering-workspace-audit` skill no longer has the line `allowed-tools: … Bash, Edit, Write`. On Claude Code that line lets every shell command run without a question until the turn ends, `rm -rf` and `git push --force` included, and the audit had it in its read-only `quick` mode too. Without the line your own permission settings decide. You get this with upgrade step 2. If you made commands from the kit's old command template, delete the line there as well.
