# Code blocks in changelog bullets arrive whole

## Fixed

- A code block under a bullet in a changelog fragment reaches `CHANGELOG.md` as it was written. Its blank lines and every line that opened with `<!--` were left out, and a line that opened with `###` was refused with advice about headings. The blank line between two paragraphs of a bullet, and what a bullet says behind a comment on the same line, arrive too. `registry_tool.py adopt` keeps the blank lines as well. After upgrade step 2, run `make registry-generate` once before `make lint`; step 6 now says so.
