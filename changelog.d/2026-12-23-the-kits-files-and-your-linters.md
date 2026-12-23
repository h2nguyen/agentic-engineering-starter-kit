# The kit's files and your linters

## Fixed

- `pytest`, started at the root of a project, no longer runs the kit's own tests as if they were the project's. A project without a test of its own used to get "208 passed"; now it gets "no tests ran".
- Ruff, Black, isort, Flake8, mypy and pyright leave the kit's Python files alone. With their default settings they used to fail in a project that had passed before the install.

## Added

- The kit's README says how to exclude the kit's Markdown and JSON files from Prettier, Biome and markdownlint, and why not to reformat them. The install instructions have the project's own format, lint and test commands run before the commit.
