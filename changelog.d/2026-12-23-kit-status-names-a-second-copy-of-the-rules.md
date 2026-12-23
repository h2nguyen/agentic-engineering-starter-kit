# kit-status names a second copy of the rules

## Fixed

- Where the kit is installed for two tools, `kit-status.sh` says which copy of the rules it did not compare, and with which `--tool` you compare it. Before, the second copy could stay at an older release under the verdict "up to date".
