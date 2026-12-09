"""Convert upstream P4-SpecTec spec files to SpecTecX .spectec notation.

Usage: convert_upstream_spec.py <upstream spec dir> <output dir>

Upstream named its spec files `.watsup` until 8a2479c6c and `.spectec` after;
both are read, and every output file is named `.spectec`.

Conversions:
- `tbl dec` becomes `dec`, and each `tbl def` row `| P => E` becomes `def $f(P) = E`.
  Upstream tries table rows in order, and SpecTecX clauses have no order. A row
  whose patterns are all `_` matches every input, so it must be the last row,
  and it gets an `-- otherwise` premise. That makes it a fallback clause, which
  applies only when no other clause does. Other overlapping rows are not
  detected.
- Rule groups are flattened: the `rulegroup ... {` line and its closing `}` go,
  and the lines between them lose the two spaces of indentation the group added.
  Upstream scopes rule names to their group, so `Callee_eval/cont` names a rule
  in several groups. Inside a labeled group `rulegroup R/g {`, a rule `R/x`
  becomes `R/g/x` and a rule `R` becomes `R/g`, which keeps the names unique.
  Rules in an unlabeled group `rulegroup R {` keep their names.
- Operators in comments are written in single quotes, as `':'`, the notation
  SpecTecX code uses. A backtick before a bracket stays. Prose that wraps an
  operator in backticks, as `...`, gets the quoted form as well. An atom that
  comments write as `EMPTY gets the underscore of SpecTecX code, as _EMPTY.
- Trailing whitespace is removed.
- `extern syntax` becomes `opaque syntax`, `extern dec` becomes `builtin dec`.
- `extern relation` becomes `relation`. Upstream implements these in Rust.
  spectecx gives ExternFunctionCall_eval and ExternMethodCall_eval rules in
  8-dynamic/8.11-eval-extern.spectec; ExternFunctionCall_eval_lctk has none.
"""

import pathlib
import re
import sys

src, dst = map(pathlib.Path, sys.argv[1:3])

# Longest first, so that `...` is not read as `..` followed by `.`.
COMMENT_OPERATORS = sorted(
    [
        "...", "..", "&&&", "{#}", "+:", "|-|", "|+|", "||", ">>", ">=", "==",
        "<=", "<<", "!=", "++", "&&", ";", ":", "=", ".", ",", "_", "?", "#",
        "-", "+", "~", "|", "^", "/", "*", "&", "%", "!",
    ],
    key=len,
    reverse=True,
)


def quote_operators(comment: str) -> str:
    comment = comment.replace("``<", "'<'").replace("``>", "'>'")
    out = []
    i = 0
    while i < len(comment):
        if comment[i] == "`":
            if comment[i + 1 : i + 2].isupper():
                out.append("_")
                i += 1
                continue
            op = next((o for o in COMMENT_OPERATORS if comment.startswith(o, i + 1)), None)
            if op is None:
                out.append("`")
                i += 1
                continue
            end = i + 1 + len(op)
            if comment[end : end + 1] == "`":
                end += 1
            out.append(f"'{op}'")
            i = end
        else:
            out.append(comment[i])
            i += 1
    return "".join(out)


def normalize(line: str) -> str:
    code, sep, comment = line.partition(";;")
    if sep:
        line = code + sep + quote_operators(comment)
    return line.rstrip()


def convert(text: str) -> str:
    out = []
    lines = text.split("\n")
    in_group = False
    group_label = None
    i = 0
    while i < len(lines):
        line = lines[i]
        m = re.match(r"^tbl def (\$[A-Za-z_][A-Za-z0-9_]*) =\s*$", line)
        if m:
            name = m.group(1)
            i += 1
            rows = []
            while i < len(lines) and (lines[i].startswith(" ") or lines[i] == ""):
                if lines[i].strip().startswith("|"):
                    rows.append(lines[i].strip()[1:].strip())
                elif lines[i].strip() and rows:
                    rows[-1] += " " + lines[i].strip()
                elif not lines[i].strip():
                    if rows and i + 1 < len(lines) and lines[i + 1].strip().startswith("|"):
                        pass
                    else:
                        break
                i += 1
            for idx, row in enumerate(rows):
                pat, expr = row.split("=>", 1)
                pat = pat.strip()
                out.append(f"def {name}({pat}) = {expr.strip()}")
                if re.fullmatch(r"_(\s*,\s*_)*", pat):
                    if idx != len(rows) - 1:
                        sys.exit(f"{name}: a row of only `_` is not the last row")
                    out.append("  -- otherwise")
            continue
        m = re.match(r"^rulegroup ([A-Za-z_][A-Za-z0-9_']*)(?:/(\S+))?\s*\{\s*$", line)
        if m:
            in_group = True
            group_label = m.group(2)
            i += 1
            continue
        if in_group and line == "}":
            in_group = False
            group_label = None
            i += 1
            continue
        if in_group and line.startswith("  "):
            line = line[2:]
        if in_group and re.match(r"^\s+rule ", line):
            line = line.lstrip()
        if in_group and group_label:
            line = re.sub(
                r"^rule ([A-Za-z_][A-Za-z0-9_']*)(/[^:\s]*)?:",
                lambda r: f"rule {r.group(1)}/{group_label}{r.group(2) or ''}:",
                line,
            )
        line = re.sub(r"^tbl dec ", "dec ", line)
        line = re.sub(r"^extern syntax ", "opaque syntax ", line)
        line = re.sub(r"^extern dec ", "builtin dec ", line)
        line = re.sub(r"^extern relation ", "relation ", line)
        out.append(line)
        i += 1
    return "\n".join(normalize(line) for line in out)


for f in sorted([*src.rglob("*.watsup"), *src.rglob("*.spectec")]):
    rel = f.relative_to(src).with_suffix(".spectec")
    target = dst / rel
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(convert(f.read_text()))
