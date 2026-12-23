# A check from the template finds its marker

## Fixed

- A check script made from `check-convention.sh.template` finds its exception marker every time. It stopped reading `git log` at the marker, and in about one run in five the shell counted that as "no marker" and failed the lint. Existing scripts are yours: where one has `git log … | grep -q "\[<marker>\]"`, write `| grep "\[<marker>\]" >/dev/null`. The guide shows the same template.
