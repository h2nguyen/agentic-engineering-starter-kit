# make test runs the project's tests

## Changed

- `make test` in a fresh install is the project's own tests. It used to run the suites of the kit's own tools and pass, also in a project whose tests failed. You put the command under `test:` in the Makefile. Until then `make test` fails and says so, and `make lint`, which CI runs, stays green and ends with a note that none of the project's tests ran. The kit's suites are the target `registry-test`, which `make lint` still runs.
- For a repository with a Makefile of its own, the installer says that the project's test target belongs on the `lint:` line, because the installed workflow runs `make lint` and nothing else.
- An existing Makefile is not changed. If the kit installed yours, upgrade step 4 shows the difference.
