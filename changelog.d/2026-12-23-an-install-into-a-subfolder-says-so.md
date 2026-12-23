# An install into a subfolder says so

## Fixed

- The installer warns when the target is a folder inside a larger git repository, such as a package of a monorepo. The gates look for `registries.json` at the top of the repository and GitHub reads workflows only there, so such an install had a green `make lint` that checked nothing.
