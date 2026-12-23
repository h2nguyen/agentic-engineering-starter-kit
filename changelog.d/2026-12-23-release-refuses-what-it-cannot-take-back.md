# `release` refuses what it cannot take back

## Fixed

- `registry_tool.py release` stops before it writes when the version has a section already (`## 1.2.1`, `### 1.2.1` or `## Version 1.2.1`), when `--version` is empty (a CI variable that was not set), or when `make registry-ids` rejects a fragment, one that still holds the template's placeholder for example. Each of these became a released section, and the fragments were deleted.
