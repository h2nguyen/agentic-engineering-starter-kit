# A wrapped list of typed links is read to its end

## Changed

- `make graph-impact` and the workspace-graph hook count the tokens on every line of a `Related:`, `Enforces:` or `Hands off to:` list that is wrapped after a comma. Only the first line was read, so a file that cited an artifact further down was missing from its impact.
- `make graph-links` prints a `NOTE` for a token on such a further line that names nothing. The gate does not fail for it, because it passed until now.
