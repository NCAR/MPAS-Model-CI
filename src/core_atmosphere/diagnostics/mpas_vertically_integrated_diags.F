! Copyright (c) 2016,  Los Alamos National Security, LLC (LANS)
! and the University Corporation for Atmospheric Research (UCAR).
!
! Unless noted otherwise source code is licensed under the BSD license.
! Additional copyright and license information can be found in the LICENSE file
! distributed with this code, or at http://mpas-dev.github.com/license.html
!
! Added by RRB: vertically-integrated / column diagnostics for the CAPERS
! intercomparison, modeled on vertically_integrated_diags.F (MPAS6.1):
!   clivi - ice water path:    column integral of (qi+qs)
!           (qs is included because, with the Thompson scheme, snow behaves
!            largely like suspended/slowly-falling ice rather than true
!            precipitation)
!   cllvi - liquid water path: column integral of qc only
!   qrvi  - column-integrated liquid precipitate: integral of qr
!   qsvi  - column-integrated solid precipitate:   integral of (qs+qg)
!   prlr  - large-scale (grid-scale) precipitation flux: rainncv / config_dt
!   prw   - total column water vapor path (copied from the existing
!           physics-computed "precipw")
!   clt   - total cloud cover, computed with the maximum-random overlap
!           recursive formula, consistent with config_radt_cld_overlap's
!           default ("maximum_random") actually used by RRTMG in this build
!
module mpas_vertically_integrated_diags

    use mpas_dmpar
    use mpas_kind_types
    use mpas_derived_types
    use mpas_pool_routines
    use mpas_constants
    use mpas_log, only : mpas_log_write

    type (MPAS_pool_type), pointer :: mesh
    type (MPAS_pool_type), pointer :: state
    type (MPAS_pool_type), pointer :: diag
    type (MPAS_pool_type), pointer :: diag_physics

    type (MPAS_clock_type), pointer :: clock

    real (kind=RKIND), pointer :: dt

    public :: vertically_integrated_diags_setup, &
              vertically_integrated_diags_compute

    private

    logical :: need_clivi, need_cllvi, need_qrvi, need_qsvi, need_prlr, need_prw, need_clt

    contains


    !-----------------------------------------------------------------------
    !  routine vertically_integrated_diags_setup
    !
    !> \brief Initialize the vertically-integrated diagnostics module
    !> \details
    !>  Saves pointers to pools used in the computation of diagnostics, and
    !>  the model timestep (needed to convert rainncv, a per-timestep
    !>  accumulation, into the prlr precipitation flux).
    !
    !-----------------------------------------------------------------------
    subroutine vertically_integrated_diags_setup(configs, all_pools, simulation_clock)

        use mpas_derived_types, only : MPAS_pool_type, MPAS_clock_type
        use mpas_pool_routines, only : mpas_pool_get_subpool, mpas_pool_get_config

        implicit none

        type (MPAS_pool_type), pointer :: configs
        type (MPAS_pool_type), pointer :: all_pools
        type (MPAS_clock_type), pointer :: simulation_clock

        clock => simulation_clock

        call mpas_pool_get_subpool(all_pools, 'mesh', mesh)
        call mpas_pool_get_subpool(all_pools, 'state', state)
        call mpas_pool_get_subpool(all_pools, 'diag', diag)
        call mpas_pool_get_subpool(all_pools, 'diag_physics', diag_physics)

        call mpas_pool_get_config(configs, 'config_dt', dt)

    end subroutine vertically_integrated_diags_setup


    !-----------------------------------------------------------------------
    !  routine vertically_integrated_diags_compute
    !
    !> \brief Compute vertically-integrated diagnostics before output is written
    !
    !-----------------------------------------------------------------------
    subroutine vertically_integrated_diags_compute()

        use mpas_atm_diagnostics_utils, only : MPAS_field_will_be_written

        implicit none

        logical :: need_any_diags

        need_clivi = MPAS_field_will_be_written('clivi')
        need_cllvi = MPAS_field_will_be_written('cllvi')
        need_qrvi  = MPAS_field_will_be_written('qrvi')
        need_qsvi  = MPAS_field_will_be_written('qsvi')
        need_prlr  = MPAS_field_will_be_written('prlr')
        need_prw   = MPAS_field_will_be_written('prw')
        need_clt   = MPAS_field_will_be_written('clt')

        need_any_diags = need_clivi .or. need_cllvi .or. need_qrvi .or. need_qsvi .or. &
                          need_prlr .or. need_prw .or. need_clt

        if (need_any_diags) then
            call do_vertically_integrated_diags(mesh, state, 1, diag)
        end if

    end subroutine vertically_integrated_diags_compute


    !==================================================================================================
    subroutine do_vertically_integrated_diags(mesh, state, time_lev, diag)
    !==================================================================================================

       !input arguments:
        type (mpas_pool_type), intent(in)  :: mesh
        type (mpas_pool_type), intent(in) :: state
        integer, intent(in) :: time_lev

       !inout arguments:
        type (mpas_pool_type), intent(inout) :: diag

       !local variables:
        integer :: iCell, k
        integer, pointer :: nCells, nCellsSolve, nVertLevels
        integer, pointer :: index_qc, index_qr, index_qi, index_qs, index_qg

        real (kind=RKIND), dimension(:,:,:), pointer :: scalars
        real (kind=RKIND), dimension(:,:), pointer :: zz, zgrid, rho_zz
        real (kind=RKIND), dimension(:,:), pointer :: cldfrac
        real (kind=RKIND), dimension(:), pointer :: rainncv, precipw

        real (kind=RKIND), dimension(:), pointer :: clivi, cllvi, qrvi, qsvi, prlr, prw, clt

        real (kind=RKIND) :: dz, clrsky, denom

        call mpas_pool_get_dimension(mesh, 'nCells', nCells)
        call mpas_pool_get_dimension(mesh, 'nCellsSolve', nCellsSolve)
        call mpas_pool_get_dimension(mesh, 'nVertLevels', nVertLevels)

        call mpas_pool_get_array(state, 'scalars', scalars, time_lev)
        call mpas_pool_get_array(state, 'rho_zz', rho_zz, time_lev)
        call mpas_pool_get_array(mesh, 'zgrid', zgrid)
        call mpas_pool_get_array(mesh, 'zz', zz)

        call mpas_pool_get_dimension(state, 'index_qc', index_qc)
        call mpas_pool_get_dimension(state, 'index_qr', index_qr)
        call mpas_pool_get_dimension(state, 'index_qi', index_qi)
        call mpas_pool_get_dimension(state, 'index_qs', index_qs)
        call mpas_pool_get_dimension(state, 'index_qg', index_qg)

        call mpas_pool_get_array(diag, 'clivi', clivi)
        call mpas_pool_get_array(diag, 'cllvi', cllvi)
        call mpas_pool_get_array(diag, 'qrvi',  qrvi)
        call mpas_pool_get_array(diag, 'qsvi',  qsvi)
        call mpas_pool_get_array(diag, 'prlr',  prlr)
        call mpas_pool_get_array(diag, 'prw',   prw)
        call mpas_pool_get_array(diag, 'clt',   clt)

        if (need_clivi) then
            clivi(:) = 0.0_RKIND
            do iCell = 1, nCells
            do k = 1, nVertLevels
               dz = zgrid(k+1,iCell) - zgrid(k,iCell)
               clivi(iCell) = clivi(iCell) + (scalars(index_qi,k,iCell) + scalars(index_qs,k,iCell)) &
                                              * rho_zz(k,iCell) * zz(k,iCell) * dz
            end do
            end do
        end if

        if (need_cllvi) then
            cllvi(:) = 0.0_RKIND
            do iCell = 1, nCells
            do k = 1, nVertLevels
               dz = zgrid(k+1,iCell) - zgrid(k,iCell)
               cllvi(iCell) = cllvi(iCell) + scalars(index_qc,k,iCell) * rho_zz(k,iCell) * zz(k,iCell) * dz
            end do
            end do
        end if

        if (need_qrvi) then
            qrvi(:) = 0.0_RKIND
            do iCell = 1, nCells
            do k = 1, nVertLevels
               dz = zgrid(k+1,iCell) - zgrid(k,iCell)
               qrvi(iCell) = qrvi(iCell) + scalars(index_qr,k,iCell) * rho_zz(k,iCell) * zz(k,iCell) * dz
            end do
            end do
        end if

        if (need_qsvi) then
            qsvi(:) = 0.0_RKIND
            do iCell = 1, nCells
            do k = 1, nVertLevels
               dz = zgrid(k+1,iCell) - zgrid(k,iCell)
               qsvi(iCell) = qsvi(iCell) + (scalars(index_qs,k,iCell) + scalars(index_qg,k,iCell)) &
                                            * rho_zz(k,iCell) * zz(k,iCell) * dz
            end do
            end do
        end if

        if (need_prlr) then
            call mpas_pool_get_array(diag_physics, 'rainncv', rainncv)
            do iCell = 1, nCells
               prlr(iCell) = rainncv(iCell) / dt
            end do
        end if

        if (need_prw) then
            call mpas_pool_get_array(diag_physics, 'precipw', precipw)
            do iCell = 1, nCells
               prw(iCell) = precipw(iCell)
            end do
        end if

        if (need_clt) then
            call mpas_pool_get_array(diag_physics, 'cldfrac', cldfrac)

            ! Maximum-random overlap, consistent with RRTMG's own
            ! config_radt_cld_overlap default ("maximum_random"): adjacent
            ! cloudy layers combine with maximum overlap; non-adjacent cloudy
            ! layers (separated by a clear layer) combine randomly. Processed
            ! from the model top (k=nVertLevels) down to the surface (k=1);
            ! clrsky tracks the running clear-sky probability.
            do iCell = 1, nCellsSolve
               clrsky = 1.0_RKIND - cldfrac(nVertLevels,iCell)
               do k = nVertLevels-1, 1, -1
                  denom = 1.0_RKIND - cldfrac(k+1,iCell)
                  if (denom > 1.0e-6_RKIND) then
                     clrsky = clrsky * (1.0_RKIND - max(cldfrac(k,iCell), cldfrac(k+1,iCell))) / denom
                  else
                     clrsky = 0.0_RKIND
                  end if
               end do
               clt(iCell) = 1.0_RKIND - clrsky
            end do
        end if

    end subroutine do_vertically_integrated_diags


    !-----------------------------------------------------------------------
    !  routine vertically_integrated_diags_reset
    !-----------------------------------------------------------------------
    subroutine vertically_integrated_diags_reset()

        implicit none

    end subroutine vertically_integrated_diags_reset


    !-----------------------------------------------------------------------
    !  routine vertically_integrated_diags_cleanup
    !-----------------------------------------------------------------------
    subroutine vertically_integrated_diags_cleanup()

        implicit none

    end subroutine vertically_integrated_diags_cleanup

end module mpas_vertically_integrated_diags
