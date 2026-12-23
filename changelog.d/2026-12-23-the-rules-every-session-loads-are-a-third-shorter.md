# The rules every session loads are a third shorter

## Changed

- The rules that a session always loads are a third shorter. A default install
  on Claude Code loads 547 lines before the first question where it loaded 770
  (with `--source-paths`: 360 where it was 421). `comments-and-annotations`,
  `documentation`, `shared-registries` and `versioning-and-changelog` are now
  the short form: every directive, the tables you act on, the checklist. The
  reasoning at length stands word for word in
  `docs/rule-reference/<rule>.md`, which no tool loads by itself (ADR-0028).
  You get this with upgrade step 3; copy the reference files too, two of them
  are new. If you edited one of these rules, merge it by hand.
- A bug earns a knowledge-base entry when its first explanation was wrong, when
  its cause was not where the symptom was, or when the first fix did not hold.
  The rules used to say "over 30 minutes to diagnose", which an agent cannot
  observe.
- A changelog bullet that breaks something for its reader opens with
  `**Breaking:**`, so whoever cuts the release sees it.
- The template for a new rule says when to open it with a `paths:` header.
- `working-principles`: a ticket comment that asks for more than you did is a
  question to you, not an order.
- The reference of `shared-registries` says what each field of `registries.json`
  means, and what happens without it: entries of a registry without `id_prefix`
  cannot be cited by a typed link.

## Fixed

- The rules no longer contradict themselves. A TODO needs a tracking id, and the
  audience check no longer sends that id away. A changelog counts as a shared
  registry although its entries carry no number, and the guide, the setup prompt
  and the tool say so too. The checklist in
  `working-principles` has no question left where "no" is the good answer, and
  says where a plan goes when there is no tracker. Of a ticket's comments, the
  newest by its reporter or a maintainer counts, not any comment that sounds
  authoritative.
- The reference of `shared-registries` promised two things that were not there:
  a display number in the generated index, and `merge=union` for AsciiDoc files.
- Commands in the rules and in the `registry-entry` skill that could not be typed
  as written now start through `scripts/python.sh` or a make target.
