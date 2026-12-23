# MADR records pass the first lint

## Fixed

- A project that keeps its decisions the MADR way passes the kit's gates as it
  is. Its records open with YAML front matter, and its template and an index
  lie beside them; the installer declared the kit's default name for the whole
  folder, and the first `make lint` failed on every file in it. Now the front
  matter is skipped, `index.md` and MADR's template files are not read as
  records, and a numbered record may carry any title in its name, capitals
  included, and an underscore after the number (`0001_use_postgresql.md`). You
  get this by copying the scripts, upgrade step 2. A folder that
  an earlier version declared with the wrong names needs its entry in
  `registries.json` corrected. `registry_tool.py init --force` does that too, but
  it writes the whole file anew, without what you added to it.
- One file without a number among numbered decision records no longer makes the
  installer give up on the numbering of all the others. It names that file, and
  the identifier gate reports it alone.
- The installer asks of existing decision records only the sections that every
  one of them has. It used to read a single record, and the gate then failed on
  any other that lacked a section.
- The documentation rule, the setup prompt and the README no longer call
  `adr-NNNN-short-title.md` the MADR convention. MADR's own names are
  `NNNN-title-with-dashes.md`; the kit supports both.
