# The scripts keep LF in every checkout

## Fixed

- The kit's scripts keep LF line endings in a checkout made with `core.autocrlf=true`, where bash started none of them (`env: 'bash\r': No such file or directory`). So does a check or a SessionStart hook made from the kit's templates. An existing install adds the five lines of the kit's `gitattributes.template` that end in `eol=lf` to its `.gitattributes` (upgrade step 4).
- `upgrade-rules.sh` started from such a checkout of the kit no longer lists every rule as different, also right after it replaced them.
- `check-kb-shape.sh` reads a knowledge base that the checkout gave CRLF line endings. It refused an entry with a `Related:` line there (`invalid Related token`), and told the reader to mend an entry that was right. You get this by upgrade step 2.
