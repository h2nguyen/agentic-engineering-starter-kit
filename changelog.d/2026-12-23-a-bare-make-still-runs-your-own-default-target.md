# A bare make still runs your own default target

## Fixed

- `make` without a target runs the first target it reads. With `include registry.mk` above your own targets, that was `registry-generate`, which rewrites the changelog. It is now your own first target again, or the `.DEFAULT_GOAL` you set, wherever in your Makefile the include line stands. In an installed Makefile a bare `make` runs `lint`. You get this with the newer `registry.mk` (upgrade step 2).
