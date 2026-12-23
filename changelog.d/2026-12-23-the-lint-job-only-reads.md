# The lint job only reads

## Security

- The lint workflow limits its token to reading the repository. The job runs the code of the pull request, and without that limit its token has the rights your repository or organization sets as the default, which can include write access. The installer does not change a `.github/workflows/lint.yml` you already have: add `permissions:` with `contents: read` below its `on:` block, as in `starter-kit/ci/lint.yml.template`. If you added steps that write, a comment on the pull request for instance, give them the one right they need.
