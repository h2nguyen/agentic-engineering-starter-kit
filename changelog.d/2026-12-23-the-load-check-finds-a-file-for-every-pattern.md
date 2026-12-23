# The load check finds a file for every pattern

## Fixed

- The `rule-load-check` skill finds a test file for a pattern without a slash, such as `*.md`, for one with a leading slash, and for one with braces. It used to find none and reported the rule as impossible to test. You get this by upgrade step 2.
- The skill no longer says that nothing else reports which rules are loaded. Claude Code does, through the hook event `InstructionsLoaded` and in `/context all`.
