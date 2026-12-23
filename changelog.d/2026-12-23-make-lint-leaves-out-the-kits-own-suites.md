# make lint leaves out the kit's own suites

## Changed

- `make lint` in a fresh install runs the five gates and your project's tests, and no longer the suites that test the kit's own tools. Those tools change only with an upgrade. The suites took most of the time (19 seconds with them, 0.3 without, on one machine) and most of the output, which an agent reads after every run. `make registry-test` runs them: once after the install, after an upgrade, and after a change to one of the kit's scripts. An existing Makefile is not changed; upgrade step 4 shows the difference. ADR-0035 records the decision.
