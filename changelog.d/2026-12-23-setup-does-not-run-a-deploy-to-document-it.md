# Setup does not run a deploy to document it

## Fixed

- The installation instructions, the setup prompt and the installer's next steps ask an agent to run each command before it writes it down. They now name the exception: a command that deploys, publishes, deletes data or changes a database is read, not run, and written down with `not run, ask first` beside it.
