# A Makefile make never reads is not installed

## Fixed

- Where the project's file is `makefile` or `GNUmakefile`, which make reads before `Makefile`, the installer no longer adds a `Makefile` that is never read, and gives the two lines that chain the gates into yours. Where both files are there, it names the one that make reads. The coverage gate reads the file make reads. What it finds in one that is not called `Makefile` is reported and fails nothing before the next major version.
