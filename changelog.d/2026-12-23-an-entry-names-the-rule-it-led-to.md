# An entry names the rule it led to

## Changed

- The `registry-entry` skill says to name the rule or check that a
  knowledge-base entry led to once more on a last line, `**Related:** RULE:<name>`.
  Without that line `make graph-impact` does not find the entry when somebody wants
  to delete the rule. You get this by upgrade step 2.
