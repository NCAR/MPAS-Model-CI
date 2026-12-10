# MPAS-A physics on the GPU

⚪ **Not started**: no OpenACC directives in the scheme's files.
🟢 **Ported**: OpenACC directives in the scheme's files on the branch listed below.
Bit-for-bit and ensemble consistency checks are required before code is committed, so they are
not tracked here.

## By suite

Each cell is the scheme that the suite uses for that slot.

| Slot | `mesoscale_reference` | `convection_permitting` |
|---|---|---|
| Microphysics | 🟢 WSM6 microphysics | ⚪ Thompson microphysics |
| Convection | 🟢 New Tiedtke convection | ⚪ Grell-Freitas convection |
| PBL | 🟢 YSU PBL | ⚪ MYNN PBL |
| Gravity-wave drag | 🟢 YSU gravity wave drag | 🟢 YSU gravity wave drag |
| Longwave radiation | 🟢 RRTMG longwave | 🟢 RRTMG longwave |
| Shortwave radiation | 🟢 RRTMG shortwave | 🟢 RRTMG shortwave |
| Cloud fraction | ⚪ Cloud fraction (Xu-Randall) | ⚪ Cloud fraction (Xu-Randall) |
| Surface layer | 🟢 Revised MM5 surface layer | ⚪ MYNN surface layer |
| Land surface | 🟢 Noah land surface | 🟢 Noah land surface |
| **Ported** | **8 of 9** | **4 of 9** |

## Porting efforts

One row per effort; two developers on one scheme means two rows.

| Scheme | Used in | Status | Code (repo @ branch, tip commit, date) | `!$acc` lines | Developer |
|---|---|---|---|---|---|
| WSM6 microphysics (`mp_wsm6`) | `mesoscale_reference` | 🟢 Ported | [NCAR/MMM-physics-gpu @ gpu-wsm6](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-wsm6) `619feda` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 165 | — |
| New Tiedtke convection (`cu_ntiedtke`) | `mesoscale_reference` | 🟢 Ported | [NCAR/MMM-physics-gpu @ gpu-ntiedtke](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-ntiedtke) `fe76375` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 468 | — |
| YSU PBL (`bl_ysu`) | `mesoscale_reference` | 🟢 Ported | [NCAR/MMM-physics-gpu @ gpu-ysu](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-ysu) `5a65977` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 278 | — |
| YSU gravity wave drag (`bl_ysu_gwdo`) | `mesoscale_reference`, `convection_permitting` | 🟢 Ported | [NCAR/MMM-physics-gpu @ gpu-gwdo](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-gwdo) `b488d68` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 117 | — |
| Revised MM5 surface layer (`sf_monin_obukhov_rev`) | `mesoscale_reference` | 🟢 Ported | [NCAR/MMM-physics-gpu @ gpu-sfclayrev](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-sfclayrev) `7647a00` 2026-12-09<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 85 | — |
| RRTMG longwave (`rrtmg_lw`) | `mesoscale_reference`, `convection_permitting` | 🟢 Ported | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 224 | — |
| RRTMG shortwave (`rrtmg_sw`) | `mesoscale_reference`, `convection_permitting` | 🟢 Ported | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 181 | — |
| Cloud fraction (Xu-Randall) (`cld_fraction`) | `mesoscale_reference`, `convection_permitting` | ⚪ Not started | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | cenamiller |
| Noah land surface (`sf_noah`) | `mesoscale_reference`, `convection_permitting` | 🟢 Ported | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref-noah](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref-noah) `4be87cc` 2026-12-04 | 55 | — |
| Thompson microphysics (`mp_thompson`) | `convection_permitting` | ⚪ Not started | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | cenamiller |
| TEMPO microphysics (`mp_tempo`) | not in a suite | 🟢 Ported | [johnmauff/TEMPO @ tempo-gpu-vector](https://github.com/johnmauff/TEMPO/tree/tempo-gpu-vector) `13af2cc` 2026-12-10 | 236 | John Dennis |
| TEMPO microphysics (`mp_tempo`) | not in a suite | 🟢 Ported | [Pranay-Reddy-Kommera/TEMPO @ pkommera/OpenACC](https://github.com/Pranay-Reddy-Kommera/TEMPO/tree/pkommera/OpenACC) `da72bb2` 2026-09-01 | 654 | Pranay Kommera |
| Grell-Freitas convection (`cu_grell_freitas`) | `convection_permitting` | ⚪ Not started | [NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | — |
| MYNN PBL (`bl_mynn`) | `convection_permitting` | ⚪ Not started | [NCAR/MMM-physics-gpu @ gpu-openacc](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-openacc) `540322c` 2026-12-04<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | — |
| MYNN surface layer (`sf_mynn`) | `convection_permitting` | ⚪ Not started | [NCAR/MMM-physics-gpu @ gpu-openacc](https://github.com/NCAR/MMM-physics-gpu/tree/gpu-openacc) `540322c` 2026-12-04<br>[NCAR/MPAS-Model-CI @ gpu-mesoscale-ref](https://github.com/NCAR/MPAS-Model-CI/tree/gpu-mesoscale-ref) `7358e51` 2026-12-04 | 0 | — |

- MPAS drivers (`mpas_atmphys_driver_*.F`) are shared by all schemes of a slot and are not counted.
- To claim a scheme or point it at your branch, edit `tools/gpu_status_registry.json` on this branch.

Generated 2026-12-10 18:17 UTC by `tools/gpu_status.py`; regenerated daily on Derecho.
