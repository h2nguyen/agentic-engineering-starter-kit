# A second job called lint is named

## Added

- Where a workflow of the project already has a job called `lint`, the installer
  names that file. The kit's workflow has a job of the same name, GitHub tells
  required checks apart by the job's name alone, and two of one name can block a
  merge. Rename one of the two, or move the steps of the kit's `lint.yml` into yours.
- Where the project has a `.github/workflows/lint.yml` of its own and no workflow
  runs `make lint`, the installer says that no CI runs the kit's gates.
