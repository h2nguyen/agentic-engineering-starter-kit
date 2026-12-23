# The installer's commands can be pasted

## Fixed

- The commands that the installer and `kit-status.sh` print quote a path with a space or an umlaut in it. `kit-status.sh --target …` ended with "No such file or directory" there.
- A command that repeats the run has every option of it, `--with-meta` and `--source-paths` included. It named the tool and the target only.
