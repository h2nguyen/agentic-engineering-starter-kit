# CI has the project's dependencies

## Fixed

- The installed `lint.yml`, the installer and the install instructions say that a CI run starts without your project's dependencies, and where to add the step that installs them. Without it `make lint` passed on your machine and failed on the first pull request, because it runs your tests.
