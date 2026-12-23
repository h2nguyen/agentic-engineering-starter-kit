# The installer looks for Python first

## Fixed

- On a machine without Python 3.9 the installer stops before it writes anything. It used to stop in the middle, with most of the kit installed, and the next run then left out every first-install step and the version record.
