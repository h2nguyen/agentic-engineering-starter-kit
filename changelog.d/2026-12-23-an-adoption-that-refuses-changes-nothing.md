# An adoption that refuses changes nothing

## Fixed

- `registry_tool.py adopt` writes only after it has read everything. A refusal half-way left the fragments written so far, and the next try stopped at them with "already exists".
- `adopt --registry debugging-kb` names an entry with no colon or dash between identifier and title (`## ISSUE-002 Queue stalls`), and one that is linked, bold or on another level (`## [ISSUE-002]: Queue stalls`). It was filed inside the entry above it, and its identifier was gone from the knowledge base. An en dash is read like the other dashes.
