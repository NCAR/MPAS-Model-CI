#!/bin/bash
# Daily cron job (cron.hpc.ucar.edu): regenerate GPU_STATUS.md and, when its content changed,
# commit that one file and push it to origin gpu-status (NCAR/MPAS-Model-CI). Nothing else is
# committed or pushed. Log: $LOG.
set -u
WT=/glade/work/cmille73/gpu_port/gpu_status          # worktree of NCAR/MPAS-Model-CI branch gpu-status
CACHE=/glade/work/cmille73/gpu_port/gpu_status_cache
LOG=/glade/work/cmille73/gpu_port/gpu_status.log
# The cron server's default python3 is 3.6 and it has no git; use 3.11 (on both hosts) and Derecho's git.
PY=/usr/bin/python3.11
export PATH=/glade/u/apps/derecho/25.10/opt/view/bin:$PATH
log() { echo "$(date '+%Y-%m-%d %H:%M') $*" >> "$LOG"; }

cd "$WT" || { log "ERROR: no worktree $WT"; exit 1; }
[ "$(git rev-parse --abbrev-ref HEAD)" = gpu-status ] || { log "ERROR: $WT is not on gpu-status"; exit 1; }
git pull -q --ff-only origin gpu-status || { log "ERROR: pull failed (registry edits upstream?)"; exit 1; }
out=$("$PY" tools/gpu_status.py --cache "$CACHE" \
        --reference NCAR/MMM-physics-gpu=/glade/work/cmille73/gpu_port/MMM-physics-gpu \
        --reference NCAR/MPAS-Model-CI=/glade/work/cmille73/MPAS-Model-CI \
        --ect-results /glade/work/cmille73/gpu_port/mpas_gpu_mesoref_harness/results \
        --bfb-results /glade/work/cmille73/gpu_port/bfb_results \
        -o GPU_STATUS.md 2>&1) || { log "ERROR: generator: $(echo "$out" | tail -1)"; exit 1; }
# Ignore the timestamp line when deciding whether anything changed.
if git diff -U0 -- GPU_STATUS.md | grep '^[-+][^-+]' | grep -qv '^[-+]Generated '; then
    git commit -q -m "GPU status: daily update" -- GPU_STATUS.md \
        && git push -q origin gpu-status \
        && log "published $(git rev-parse --short HEAD)" \
        || log "ERROR: commit/push failed"
else
    git checkout -q -- GPU_STATUS.md
    log "no change"
fi
