#!/usr/bin/env python3
"""Write GPU_STATUS.md: how much of each MPAS-A physics suite runs verified on the GPU, and
where each scheme's porting code lives.

Input: tools/gpu_status_registry.json, one entry per porting effort (scheme, repo @ branch,
files, developer). Everything else is read from git and from GPU test result files:
  * each repo is mirrored (bare clone) under --cache and fetched from GitHub on every run;
  * which scheme fills which slot of a suite comes from mpas_atmphys_control.F (suite_source);
  * status of a scheme in a suite:
      ⚪ Not started   no OpenACC directive in any listed file
      🟡 In progress   OpenACC present, not verified in this suite
      🟢 Verified      OpenACC present, and a passing GPU test of this suite ran with files
                       identical to every listed branch tip: an ECT, or a bit-for-bit
                       gpu_vs_host check (repos a result records: see ect_commit_keys)
  * GPU ECT results: ect_*.RESULT files written by the Derecho harness (--ect-results);
    suite defaults to mesoscale_reference.
  * GPU bit-for-bit results: bfb_*.RESULT files (--bfb-results), strict-math build, one
    key=value per line: result=PASS|FAIL, check=determinism|gpu_vs_host|baseline,
    suite=<physics suite>, commit=<MMM-physics-gpu commit>, worktree_commit=<MPAS-Model-CI
    commit>, label=, job=, optional baseline=<commit compared against>. Only gpu_vs_host
    verifies; determinism and baseline are listed. Files without suite= are ignored.

Reads only; never commits. Python 3.9 or newer, git on PATH.
"""

import argparse
import datetime
import fnmatch
import glob
import json
import os
import re
import subprocess
import sys

NOT_STARTED, IN_PROGRESS, VERIFIED = "⚪", "🟡", "🟢"
ORDER = [NOT_STARTED, IN_PROGRESS, VERIFIED]
VERIFYING_BFB = "gpu_vs_host"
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
    --reference lend their objects (saves download; makes local-only commits resolvable)."""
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


def result_passes(dirs, pattern, default_suite=None):
    """Passing GPU results (ect_*.RESULT or bfb_*.RESULT): dicts with the result fields,
    reverts and file date, newest first."""
    passes = []
    for directory in dirs:
        for path in glob.glob(os.path.join(directory, pattern)):
            fields, reverts = {}, {}
            for line in open(path, errors="replace"):
                revert = re.match(r"PHYS_REVERT applied:\s*(\w+):(\S+)", line)
                if revert:
                    reverts.update({f: revert.group(1) for f in revert.group(2).split("+")})
                    continue
                for key, value in re.findall(r"(\w+)=(\"[^\"]*\"|\S+)", line):
                    fields.setdefault(key, value.strip('"'))
            if default_suite:
                fields.setdefault("suite", default_suite)
            if fields.get("result") == "PASS" and fields.get("mode", "gpu") == "gpu" \
                    and fields.get("suite"):
                fields["reverts"] = reverts
                fields["date"] = datetime.date.fromtimestamp(os.path.getmtime(path)).isoformat()
                passes.append(fields)
    return sorted(passes, key=lambda p: p["date"], reverse=True)


def covered(result, locations, keys):
    """True when the run used files identical to every location's branch tip."""
    for loc in locations:
        key = keys.get(loc["repo"])
        commit = result.get(key) if key else None
        if not commit or git(loc["path"], "cat-file", "-e", commit + "^{commit}",
                             check=False).returncode != 0:
            return False
        reverts = result["reverts"] if key == "commit" else {}
        for f in loc["files"]:
            if git(loc["path"], "diff", "--quiet", reverts.get(f, commit), loc["tip"], "--", f,
                   check=False).returncode != 0:
                return False
    return True


def evidence(kind, p):
    job = p.get("job", "").split(".")[0]
    return f"{kind} `{p['suite']}` {p['date']}" + (f" (job {job})" if job else "")


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--registry", default=os.path.join(here, "gpu_status_registry.json"))
    parser.add_argument("--cache", required=True, help="directory for the bare repo mirrors")
    parser.add_argument("--reference", action="append", default=[], metavar="OWNER/REPO=PATH",
                        help="local clone whose objects a new mirror borrows (repeatable)")
    parser.add_argument("--ect-results", action="append", default=[],
                        help="directory with ect_*.RESULT files (repeatable)")
    parser.add_argument("--bfb-results", action="append", default=[],
                        help="directory with bfb_*.RESULT files (repeatable)")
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
    ect_passes = result_passes(args.ect_results, "ect_*.RESULT", "mesoscale_reference")
    bfb_passes = result_passes(args.bfb_results, "bfb_*.RESULT")
    keys = reg["ect_commit_keys"]
    tested = {p["suite"] for p in ect_passes} | \
             {p["suite"] for p in bfb_passes if p.get("check") == VERIFYING_BFB}

    rows, best = [], {}   # best[(suite, scheme)] = (status, label) of the most advanced effort
    for effort in reg["efforts"]:
        locations, code_cells, acc = [], [], 0
        for loc in effort["code"]:
            path = repo_path(loc["repo"])
            tip = git(path, "rev-parse", loc["branch"]).stdout.strip()
            files = resolve(path, tip, loc["files"])
            acc += acc_lines(path, tip, files)
            date = git(path, "log", "-1", "--format=%cs", tip).stdout.strip()
            locations.append({"repo": loc["repo"], "path": path, "tip": tip, "files": files})
            code_cells.append(f"[{loc['repo']} @ {loc['branch']}](https://github.com/{loc['repo']}/tree/"
                              f"{loc['branch']}) `{tip[:7]}` {date}")
        # Newest covering pass per suite (ECT) and per (suite, check) (bit-for-bit).
        ect, bfb = {}, {}
        for p in ect_passes if acc else []:
            if p["suite"] not in ect and covered(p, locations, keys):
                ect[p["suite"]] = p
        for p in bfb_passes if acc else []:
            k = (p["suite"], p.get("check", "?"))
            if k not in bfb and covered(p, locations, keys):
                bfb[k] = p
        verified = set(ect) | {s for s, c in bfb if c == VERIFYING_BFB}
        in_suites = [s for s in reg["suites"] if effort["scheme"] in suite_map[s].values()]
        for s in in_suites:
            st = VERIFIED if s in verified else IN_PROGRESS if acc else NOT_STARTED
            k = (s, effort["scheme"])
            if k not in best or ORDER.index(st) > ORDER.index(best[k][0]):
                best[k] = (st, effort["label"])
        proof = [evidence("ECT", p) for s, p in sorted(ect.items())]
        proof += [evidence(f"bit-for-bit {c}", p) for (s, c), p in sorted(bfb.items())]
        status = ", ".join(f"{VERIFIED} `{s}`" for s in sorted(verified)) or \
            (IN_PROGRESS if acc else NOT_STARTED)
        where = ", ".join(f"`{s}`" for s in in_suites) or "not in a suite"
        rows.append(f"| {effort['label']} (`{effort['scheme']}`) | {where} | {status} | "
                    + "<br>".join(code_cells) + f" | {acc} | {'<br>'.join(proof) or '—'} | "
                    f"{effort.get('developer', '') or '—'} |")

    # Suite matrix: one row per slot, one column per suite.
    slots = []
    for s in reg["suites"]:
        slots += [k for k in suite_map[s] if k not in slots]
    matrix = ["| Slot | " + " | ".join(f"`{s}`" for s in reg["suites"]) + " |",
              "|---|" + "---|" * len(reg["suites"])]
    totals = {s: 0 for s in reg["suites"]}
    for slot in slots:
        cells = []
        for s in reg["suites"]:
            scheme = suite_map[s].get(slot)
            if not scheme:
                cells.append("")
                continue
            st, label = best.get((s, scheme), (NOT_STARTED, f"`{scheme}`"))
            totals[s] += st == VERIFIED
            cells.append(f"{st} {label}")
        matrix.append(f"| {SLOT_NAMES.get(slot, slot)} | " + " | ".join(cells) + " |")
    matrix.append("| **Verified on GPU** | " + " | ".join(
        f"**{totals[s]} of {len(suite_map[s])}**" for s in reg["suites"]) + " |")
    untested = [f"`{s}`" for s in reg["suites"] if s not in tested]
    untested_note = (f"\nNo GPU ECT or bit-for-bit `{VERIFYING_BFB}` test has passed in "
                     f"{', '.join(untested)} yet, so no scheme can be 🟢 there.\n") if untested else ""

    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    text = f"""# MPAS-A physics on the GPU

Status of each scheme: ⚪ not started (no OpenACC), 🟡 in progress (OpenACC, not verified),
🟢 verified on the GPU in that suite (see the end of the page for the exact rules).

## By suite

Each cell is the scheme that the suite uses for that slot, and its status when run in that suite.
{untested_note}
{chr(10).join(matrix)}

## Porting efforts

One row per effort. Two developers on one scheme means two rows.

| Scheme | Used in | Status | Code (repo @ branch, tip commit, date) | `!$acc` lines | Passing GPU tests of this code | Developer |
|---|---|---|---|---|---|---|
{chr(10).join(rows)}

## Rules

- **🟢 Verified in a suite**: a GPU test of that suite passed with files identical to every branch
  listed for the scheme. Either an ensemble consistency test (ECT: statistically consistent with a
  CPU ensemble), or a bit-for-bit `gpu_vs_host` check (scheme on the GPU identical to the same
  scheme on the host, strict math: `-Mnofma -gpu=math_uniform`). Each test is a full model run of
  the suite, so it verifies all schemes in it at once. A pass counts only for the suite it ran.
  The only GPU ECT so far is global 120 km `mesoscale_reference`.
- Bit-for-bit `determinism` (two GPU runs identical) and `baseline` (identical to an earlier
  commit) checks are listed but do not make a scheme 🟢.
- When a branch gets a new commit that changes a scheme's files, it drops back to 🟡 until a test
  passes with the new code.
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
