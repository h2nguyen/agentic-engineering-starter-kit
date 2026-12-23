# The documents say what the kit does

## Changed

- The guide opens with a reading path for newcomers, less than a quarter of its
  text, and links its sections. Its steps for a new and an existing project
  start with the installer, are numbered through, and name the command for a
  knowledge-base entry instead of a number to type.
- The changelog template links Keep a Changelog 2.0.0. The six categories and the
  file format are the same as in 1.1.0. Your own `CHANGELOG.md` stays as it is.

- The guide's directory tree (§ 3.1) names everything an install brings, and
  marks what comes later.

## Fixed

- Both opt-in weekly workflows use the network, not only the check for a newer
  kit. The installer's question, `INSTALLING.md`, the setup prompt and the README
  now say so, and that with a secret set the feedback digest lets a Claude model
  read the repository's files.
- Installing by hand from the README's table left out `registries.json`. `make
  lint` was green and three of its five gates had checked nothing. The table now
  names the command that writes the file, and the five test suites to leave out.
- The guide told you three times to copy the kit into your repository. Such an
  install records no version, so no upgrade check can read it. It now says to
  clone the kit outside the project, like every other document.
- The guide's path for an existing project began with a `CLAUDE.md` at which the
  installer then stopped.
