# A re-run takes the tool from the record

## Fixed

- `bootstrap.sh` without `--tool` uses the tool that `.starter-kit-version` names. Before, a re-run on an install for Cursor took it for one for `AGENTS.md` readers, and one in a repository with the files of two tools stopped and asked, so the first upgrade step did not run as written.
