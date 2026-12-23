# Files that are not UTF-8 are named

## Fixed

- A changelog, knowledge base or decision record that is not UTF-8 no longer ends the installer with a traceback and most of the kit installed. The gates and `adopt` name the file and the line, and how to convert it, also from the UTF-16 that Windows PowerShell 5 redirects into.
- A decision record that opens with a byte-order mark is read. It failed with "fragment has no title".
