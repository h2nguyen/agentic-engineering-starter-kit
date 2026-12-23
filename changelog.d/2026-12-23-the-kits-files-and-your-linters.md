# The kit's files and your linters

## Fixed

- Ruff, Black, isort, Flake8, mypy and pyright leave the kit's Python files alone. With their default settings they used to fail in a project that had passed before the install.

## Added

- The kit's README and the install instructions say how to leave the kit's own tests out of a `pytest` run at the root of a project: `pytest --ignore=scripts/tests`. Without it they count as the project's, and a project without a test of its own passes.
- The kit's README says how to exclude the kit's Markdown and JSON files from Prettier, Biome and markdownlint, and why not to reformat them. The install instructions have the project's own format, lint and test commands run before the commit.
