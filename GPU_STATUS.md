# MPAS-A physics on the GPU

Status of each scheme: ⚪ not started (no OpenACC), 🟡 in progress (OpenACC, not verified),
🟢 verified on the GPU in that suite (see the end of the page for the exact rules).

## By suite

Each cell is the scheme that the suite uses for that slot, and its status when run in that suite.

No GPU ECT or bit-for-bit `gpu_vs_host` test has passed in `convection_permitting` yet, so no scheme can be 🟢 there.

| Slot | `mesoscale_reference` | `convection_permitting` |
|---|---|---|
| Microphysics | 🟢 WSM6 microphysics | ⚪ Thompson microphysics |
| Convection | 🟢 New Tiedtke convection | ⚪ Grell-Freitas convection |
| PBL | 🟢 YSU PBL | ⚪ MYNN PBL |
| Gravity-wave drag | 🟢 YSU gravity wave drag | 🟡 YSU gravity wave drag |
| Longwave radiation | 🟢 RRTMG longwave | 🟡 RRTMG longwave |
| Shortwave radiation | 🟢 RRTMG shortwave | 🟡 RRTMG shortwave |
| Cloud fraction | ⚪ Cloud fraction (Xu-Randall) | ⚪ Cloud fraction (Xu-Randall) |
| Surface layer | 🟢 Revised MM5 surface layer | ⚪ MYNN surface layer |
| Land surface | 🟢 Noah land surface | 🟡 Noah land surface |
| **Verified on GPU** | **8 of 9** | **0 of 9** |

## Porting efforts

One row per effort. Two developers on one scheme means two rows.

| Scheme | Used in | Status | Code (repo @ branch, tip commit, date) | `!$acc` lines | Passing GPU tests of this code | Developer |
|---|---|---|---|---|---|---|
| WSM6 microphysics (`mp_wsm6`) | `mesoscale_reference` | 🟢 `mesoscale_reference` | [NCAR/MMM-physics-gpu @ gpu-wsm6](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-wsm6) `619feda` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 165 | ECT `mesoscale_reference` 2026-12-09 (job 8467457) | — |
| New Tiedtke convection (`cu_ntiedtke`) | `mesoscale_reference` | 🟢 `mesoscale_reference` | [NCAR/MMM-physics-gpu @ gpu-ntiedtke](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-ntiedtke) `fe76375` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 468 | ECT `mesoscale_reference` 2026-12-09 (job 8467457) | — |
| YSU PBL (`bl_ysu`) | `mesoscale_reference` | 🟢 `mesoscale_reference` | [NCAR/MMM-physics-gpu @ gpu-ysu](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-ysu) `5a65977` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 278 | ECT `mesoscale_reference` 2026-12-09 (job 8467457) | — |
| YSU gravity wave drag (`bl_ysu_gwdo`) | `mesoscale_reference`, `convection_permitting` | 🟢 `mesoscale_reference` | [NCAR/MMM-physics-gpu @ gpu-gwdo](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-gwdo) `b488d68` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 117 | ECT `mesoscale_reference` 2026-12-09 (job 8467457) | — |
| Revised MM5 surface layer (`sf_monin_obukhov_rev`) | `mesoscale_reference` | 🟢 `mesoscale_reference` | [NCAR/MMM-physics-gpu @ gpu-sfclayrev](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-sfclayrev) `7647a00` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 85 | ECT `mesoscale_reference` 2026-12-09 (job 8467457) | — |
| RRTMG longwave (`rrtmg_lw`) | `mesoscale_reference`, `convection_permitting` | 🟢 `mesoscale_reference` | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 224 | ECT `mesoscale_reference` 2026-12-09 (job 8467457) | — |
| RRTMG shortwave (`rrtmg_sw`) | `mesoscale_reference`, `convection_permitting` | 🟢 `mesoscale_reference` | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 181 | ECT `mesoscale_reference` 2026-12-09 (job 8467457) | — |
| Cloud fraction (Xu-Randall) (`cld_fraction`) | `mesoscale_reference`, `convection_permitting` | ⚪ | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | — | cenamiller |
| Noah land surface (`sf_noah`) | `mesoscale_reference`, `convection_permitting` | 🟢 `mesoscale_reference` | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref-noah](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref-noah) `4be87cc` 2026-12-04 | 55 | ECT `mesoscale_reference` 2026-12-04 (job 8390435) | — |
| Thompson microphysics (`mp_thompson`) | `convection_permitting` | ⚪ | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | — | cenamiller |
| TEMPO microphysics (`mp_tempo`) | not in a suite | 🟡 | [johnmauff/TEMPO @ tempo-gpu-vector](https://github.com/johnmauff/TEMPO/tree/tempo-gpu-vector) `13af2cc` 2026-12-10 | 236 | — | John Dennis |
| TEMPO microphysics (`mp_tempo`) | not in a suite | 🟡 | [Pranay-Reddy-Kommera/TEMPO @ pkommera/OpenACC](https://github.com/Pranay-Reddy-Kommera/TEMPO/tree/pkommera/OpenACC) `da72bb2` 2026-09-01 | 654 | — | Pranay Kommera |
| Grell-Freitas convection (`cu_grell_freitas`) | `convection_permitting` | ⚪ | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | — | — |
| MYNN PBL (`bl_mynn`) | `convection_permitting` | ⚪ | [NCAR/MMM-physics-gpu @ gpu-openacc](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-openacc) `540322c` 2026-12-04<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | — | — |
| MYNN surface layer (`sf_mynn`) | `convection_permitting` | ⚪ | [NCAR/MMM-physics-gpu @ gpu-openacc](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-openacc) `540322c` 2026-12-04<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | — | — |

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

Generated 2026-12-10 18:10 UTC by `tools/gpu_status.py`; regenerated daily on Derecho.
