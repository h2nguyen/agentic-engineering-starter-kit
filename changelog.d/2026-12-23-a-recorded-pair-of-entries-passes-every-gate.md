# A recorded pair of entries passes every gate

## Fixed

- Two numbered knowledge-base entries that both landed under one number can be
  recorded as a pair in `.registry-id-duplicate-allowlist`, as the
  `shared-registries` rule says. `check-kb-shape.sh` did not read that file, so
  `make lint` stayed red, and its message forbade the only change left. It now
  accepts the recorded pair, still fails on a third entry with that number, and
  names the file where the pair belongs. You get this by upgrade step 2.
- The `registry-conflict-triage` skill renames an entry that has not landed yet.
  It used to search the whole repository for the identifier first, found it in
  the generated knowledge base every time, and so recorded a pair where one
  rename was enough. It now looks at what the branch itself adds. You get this by
  upgrade step 2.
