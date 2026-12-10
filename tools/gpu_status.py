#!/usr/bin/env python3
"""Write GPU_STATUS.md: which MPAS-A physics schemes are ported to the GPU, per suite, and
where each scheme's porting code lives.

Input: tools/gpu_status_registry.json, one entry per porting effort (scheme, repo @ branch,
files, developer). Everything else is read from git:
  * each repo is mirrored (bare clone) under --cache and fetched from GitHub on every run;
  * which scheme fills which slot of a suite comes from mpas_atmphys_control.F (suite_source);
  * status of an effort:
      ⚪ Not started   no OpenACC directive in any listed file
      🟢 Ported        OpenACC directives in the listed files at the branch tip
Correctness (bit-for-bit and ECT) is a gate before code is committed, so it is not reported.

Reads only; never commits. Python 3.9 or newer, git on PATH.
"""

import argparse
import datetime
import fnmatch
import json
import os
import re
import subprocess
import sys

NOT_STARTED, PORTED = "⚪", "🟢"
ACC = re.compile(r"^\s*!\$acc\b", re.M | re.I)
SUITE_IF = re.compile(r"trim\(config_physics_suite\)\s*==\s*'(\w+)'", re.I)
SUITE_SET = re.compile(r"config_(\w+)_scheme\s*=\s*'(\w+)'", re.I)
SLOT_NAMES = {"microp": "Microphysics", "convection": "Convection", "pbl": "PBL",
              "gwdo": "Gravity-wave drag", "sfclayer": "Surface layer", "lsm": "Land surface",
              "radt_lw": "Longwave radiation", "radt_sw": "Shortwave radiation",
              "radt_cld": "Cloud fraction"}


def git(repo, *args, check=True):
    result = subprocess.run(["git", "-C", repo] + list(args), stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, universal_newlines=True)
    if check and result.returncode != 0:
        sys.exit(f"git -C {repo} {' '.join(args)}: {result.stderr.strip()}")
    return result


def mirror(cache, repo, references):
    """Bare clone of github.com/<repo> under cache, fetched now. Local clones given with
    --reference lend their objects (saves download)."""
    path = os.path.join(cache, repo.replace("/", "__") + ".git")
    url = f"git@github.com:{repo}.git"
    if not os.path.isdir(path):
        cmd = ["git", "clone", "-q", "--bare"]
        if references.get(repo):
            cmd += ["--reference", references[repo]]
        subprocess.run(cmd + [url, path], check=True)
    git(path, "fetch", "-q", "--prune", url, "+refs/heads/*:refs/heads/*")
    return path


def resolve(repo_path, branch, patterns):
    names = git(repo_path, "ls-tree", "-r", "--name-only", branch).stdout.split()
    files = []
    for pattern in patterns:
        hits = [n for n in names if fnmatch.fnmatchcase(n, pattern)]
        if not hits:
            sys.exit(f"{pattern} not in {branch} of {repo_path}")
        files += [h for h in hits if h not in files]
    return files


def acc_lines(repo_path, ref, files):
    return sum(len(ACC.findall(git(repo_path, "show", f"{ref}:{f}").stdout)) for f in files)


def suites(text, wanted):
    """{suite: {slot: scheme}} from the config_physics_suite blocks of mpas_atmphys_control.F."""
    out, current = {s: {} for s in wanted}, None
    for line in text.splitlines():
        code = line.split("!", 1)[0]
        match = SUITE_IF.search(code)
        if match:
            current = match.group(1) if match.group(1) in out else None
            continue
        if re.match(r"\s*(end\s*if|else)\b", code, re.I):
            current = None
        if current:
            out[current].update(SUITE_SET.findall(code))
    return out


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--registry", default=os.path.join(here, "gpu_status_registry.json"))
    parser.add_argument("--cache", required=True, help="directory for the bare repo mirrors")
    parser.add_argument("--reference", action="append", default=[], metavar="OWNER/REPO=PATH",
                        help="local clone whose objects a new mirror borrows (repeatable)")
    parser.add_argument("-o", "--output", default="GPU_STATUS.md")
    args = parser.parse_args()

    reg = json.load(open(args.registry))
    references = dict(r.split("=", 1) for r in args.reference)
    os.makedirs(args.cache, exist_ok=True)
    mirrors = {}

    def repo_path(repo):
        if repo not in mirrors:
            mirrors[repo] = mirror(args.cache, repo, references)
        return mirrors[repo]

    src = reg["suite_source"]
    control = git(repo_path(src["repo"]), "show", f"{src['branch']}:{src['file']}").stdout
    suite_map = suites(control, reg["suites"])

    rows, ported = [], set()   # schemes with at least one ported effort
    for effort in reg["efforts"]:
        code_cells, acc = [], 0
        for loc in effort["code"]:
            path = repo_path(loc["repo"])
            tip = git(path, "rev-parse", loc["branch"]).stdout.strip()
            acc += acc_lines(path, tip, resolve(path, tip, loc["files"]))
            date = git(path, "log", "-1", "--format=%cs", tip).stdout.strip()
            code_cells.append(f"[{loc['repo']} @ {loc['branch']}](https://github.com/{loc['repo']}/tree/"
                              f"{loc['branch']}) `{tip[:7]}` {date}")
        if acc:
            ported.add(effort["scheme"])
        in_suites = [s for s in reg["suites"] if effort["scheme"] in suite_map[s].values()]
        where = ", ".join(f"`{s}`" for s in in_suites) or "not in a suite"
        status = f"{PORTED} Ported" if acc else f"{NOT_STARTED} Not started"
        rows.append(f"| {effort['label']} (`{effort['scheme']}`) | {where} | {status} | "
                    + "<br>".join(code_cells) + f" | {acc} | {effort.get('developer', '') or '—'} |")

    # Suite matrix: one row per slot, one column per suite.
    slots = []
    for s in reg["suites"]:
        slots += [k for k in suite_map[s] if k not in slots]
    labels = {}
    for effort in reg["efforts"]:
        labels.setdefault(effort["scheme"], effort["label"])
    matrix = ["| Slot | " + " | ".join(f"`{s}`" for s in reg["suites"]) + " |",
              "|---|" + "---|" * len(reg["suites"])]
    for slot in slots:
        cells = []
        for s in reg["suites"]:
            scheme = suite_map[s].get(slot)
            cells.append(f"{PORTED if scheme in ported else NOT_STARTED} "
                         f"{labels.get(scheme, f'`{scheme}`')}" if scheme else "")
        matrix.append(f"| {SLOT_NAMES.get(slot, slot)} | " + " | ".join(cells) + " |")
    matrix.append("| **Ported** | " + " | ".join(
        f"**{sum(v in ported for v in suite_map[s].values())} of {len(suite_map[s])}**"
        for s in reg["suites"]) + " |")

    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    text = f"""# MPAS-A physics on the GPU

⚪ **Not started**: no OpenACC directives in the scheme's files.
🟢 **Ported**: OpenACC directives in the scheme's files on the branch listed below.
Bit-for-bit and ensemble consistency checks are required before code is committed, so they are
not tracked here.

## By suite

Each cell is the scheme that the suite uses for that slot.

{chr(10).join(matrix)}

## Porting efforts

One row per effort; two developers on one scheme means two rows.

| Scheme | Used in | Status | Code (repo @ branch, tip commit, date) | `!$acc` lines | Developer |
|---|---|---|---|---|---|
{chr(10).join(rows)}

- MPAS drivers (`mpas_atmphys_driver_*.F`) are shared by all schemes of a slot and are not counted.
- To claim a scheme or point it at your branch, edit `tools/gpu_status_registry.json` on this branch.

Generated {now} by `tools/gpu_status.py`; regenerated daily on Derecho.
"""
    with open(args.output, "w") as out:
        out.write(text)
    print(f"{args.output}: {len(rows)} efforts, {len(slots)} slots")
    return 0


if __name__ == "__main__":
    sys.exit(main())
