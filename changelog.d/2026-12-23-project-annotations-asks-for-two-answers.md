# project-annotations.md asks for two answers

## Changed

- A new `project-annotations.md` asks for two answers instead of six: what a ticket reference looks like, and which markers your own tooling reads out of comments. The other four are written down for a project that uses the kit's registries and gates; check that they are true in yours. An existing file is yours and stays as it is.

## Fixed

- The search in `starter-kit/README.md` for the markers that your tooling reads out of comments covers the project's source files. It read configuration files only, found nothing in a project full of `eslint-disable` comments, and the text called that a valid answer.
