# The scripts keep LF in every checkout

## Fixed

- The kit's scripts keep LF line endings in a checkout made with `core.autocrlf=true`, where bash started none of them (`env: 'bash\r': No such file or directory`). An existing install adds the three `scripts/` lines of the kit's `gitattributes.template` to its `.gitattributes`.
