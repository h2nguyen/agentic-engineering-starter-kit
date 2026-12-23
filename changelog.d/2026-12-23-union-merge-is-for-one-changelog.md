# Union merge is for one changelog

## Fixed

- The kit's `.gitattributes` gives `merge=union` to the `CHANGELOG.md` at the root and to no other. Git also merged the changelog of a package that way: where two releases had conflicted, it now wrote the entries of one under the heading of the other, and no gate reads that file. An existing install puts a slash in front of `CHANGELOG.md` in its `.gitattributes` (upgrade step 4). A changelog in another folder that `registries.json` declares gets a line of its own.
