# An entry that quotes the end marker of its region is refused by name

## Fixed

- A knowledge-base entry or changelog bullet that quoted `END GENERATED: <registry>`, in a write-up about the kit itself for example, made `make registry-drift` fail for good: the region ended at the quotation, and each `make registry-generate` added the rest of the entry once more. The tool now names the line and says how to write it. A changelog bullet that quotes the `BEGIN GENERATED` marker had the same effect and is named as well.
