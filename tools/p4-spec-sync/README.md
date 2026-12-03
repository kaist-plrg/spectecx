# Upstream P4 specification synchronization tool

`sync.sh` regenerates `spectec/specs/p4` from a revision of upstream [P4-SpecTec](https://github.com/kaist-plrg/p4-spectec). It restores the guards upstream no longer writes by hand, converts upstream's notation to SpecTecX's with `convert_upstream_spec.py`, and applies spectecx's own patches. The comments in `sync.sh` explain each step.

Run it with a clone of upstream that contains the revision:

```bash
tools/p4-spec-sync/sync.sh <path to p4-spectec> <revision>
```

The clone is only read. The script deletes the section directories `0-aux` … `9-arch` and writes the converted ones in their place, so files upstream removed disappear and any local edit not kept in a patch is lost. `dune`, `p4.spec`, and `8-dynamic/8.11-eval-extern.spectec` are kept.

Afterwards, review `git diff`, then run `dune build @runtest`, `dune promote`, and `make test`.
