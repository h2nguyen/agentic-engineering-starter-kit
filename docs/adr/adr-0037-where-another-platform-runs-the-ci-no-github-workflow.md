# Where another platform runs the CI, no GitHub workflow is installed

## Status

Accepted

**Related:** ADR-0002, ADR-0010, ADR-0014, ADR-0019

## Context

The gates run anywhere. The workflow that runs them for every pull request is GitHub's, and so are the two weekly ones. ADR-0019 says so in one line, "Not covered. Hosting platforms other than GitHub", which an adopter does not read.

A test install into a repository with a `.gitlab-ci.yml` wrote `.github/workflows/lint.yml`. The coverage gate then printed `OK: CI invokes 'make lint' directly`, for a file that GitLab never reads. The last step told the user to look at `gh run list`. Every gate was green and none of them ran on a merge request.

Options:

- **Say it in the documents only.** The gate goes on calling the unread file coverage.
- **Ship a job file for each platform.** Nobody here can run one, and an untested file is what the kit warns about. In most projects the job also goes into a file that already exists, which the installer never edits.
- **Read the address of the remote.** On the day of an install there may be none, and a repository can be mirrored to a second host.
- **Read the files.** Another platform's CI file and no GitHub workflow say who runs the CI. A project on such a platform that has no CI file yet is not recognised.

## Decision

Beside a `.gitlab-ci.yml`, `bitbucket-pipelines.yml`, `azure-pipelines.yml`, `Jenkinsfile` or `.circleci/config.yml`, and with no workflow in the target's `.github/workflows/` but the kit's two weekly ones, the installer will leave its lint workflow out. It tells the user which file gets a job that runs `make lint`, and the kit's README has that job for GitLab. The two weekly workflows are not offered there; the flags that name them still install them.

The coverage gate reads GitHub's workflows as before. It will say so where it finds none, and name another platform's CI file where it finds one beside them. Beside such a file it will also skip where no push, pull request or merge queue starts a workflow: a weekly one is not the project's CI.

## Consequences

**Easier.** Nothing on such a platform claims a check that does not run, and the one thing to add is named.

**Harder.** The job is written by hand, and no gate can see whether it is there. The example for GitLab is written from its documentation and has not been run.

**An existing install is not changed.** Its workflow file stays, the gate prints a note beside its OK, and nothing that passed before fails.
