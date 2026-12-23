# Adopting a knowledge base keeps names and chapters

## Fixed

- `registry_tool.py adopt --registry debugging-kb` takes entries that are named by date (`## ISSUE-2026-11-14-flaky-login: …`) and keeps their names. It refused them and asked for a setting that did not fit. Where the entries and `registries.json` do not agree, it now names the setting that fits; where the entries have several forms, it says that they need one.
- It names a chapter heading between the entries (`# Frontend`) and changes nothing. The heading had become text of the entry above it, and the chapter's entries were sorted away from it.
- It keeps the line breaks and the blank lines of an entry as they were written.
- Where a changelog or a knowledge base has lost the two marker lines around its generated part, `adopt` puts them back, unless other text stands right next to the entries. In a changelog it had written every entry into a second file, so that each one stood there twice, with every check green. An entry that a file under the fragment directory holds already, word for word, is named, with that file, and nothing is changed.
