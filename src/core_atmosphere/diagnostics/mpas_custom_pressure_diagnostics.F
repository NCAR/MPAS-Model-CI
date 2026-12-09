! Copyright (c) 2016,  Los Alamos National Security, LLC (LANS)
! and the University Corporation for Atmospheric Research (UCAR).
!
! Unless noted otherwise source code is licensed under the BSD license.
! Additional copyright and license information can be found in the LICENSE file
! distributed with this code, or at http://mpas-dev.github.com/license.html
!
! Added by RRB: custom multi-variable isobaric diagnostics for the CAPERS
! intercomparison. Interpolates ta, ua, va, wa, rhoa, qv, qi, qs, qr, qc, qg,
! nc, nr, and gpsm (geopotential height above the surface) to a fixed set of
! 25 user-specified pressure levels, all sharing a single output dimension
! named "level" (see Registry_custom_pressure.xml). Modeled directly on the
! interpolation machinery in mpas_isobaric_diagnostics.F.
!
module mpas_custom_pressure_diagnostics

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

    public :: custom_pressure_diagnostics_setup, &
              custom_pressure_diagnostics_compute

    private

    logical :: need_ta, need_ua, need_va, need_wa, need_rhoa, &
               need_qv, need_qi, need_qs, need_qr, need_qc, need_qg, &
               need_nc, need_nr, need_gpsm
    logical :: need_cloud_fallspeed, need_rain_fallspeed, need_ice_fallspeed, &
               need_snow_fallspeed, need_graupel_fallspeed


    contains


    !-----------------------------------------------------------------------
    !  routine custom_pressure_diagnostics_setup
    !
    !> \brief Set up the custom pressure-level diagnostics module
    !> \details
    !>  Saves pointers to pools used in the computation of diagnostics.
    !
    !-----------------------------------------------------------------------
    subroutine custom_pressure_diagnostics_setup(all_pools, simulation_clock)

        use mpas_derived_types, only : MPAS_pool_type, MPAS_clock_type
        use mpas_pool_routines, only : mpas_pool_get_subpool

        implicit none

        type (MPAS_pool_type), pointer :: all_pools
        type (MPAS_clock_type), pointer :: simulation_clock

        clock => simulation_clock

        call mpas_pool_get_subpool(all_pools, 'mesh', mesh)
        call mpas_pool_get_subpool(all_pools, 'state', state)
        call mpas_pool_get_subpool(all_pools, 'diag', diag)
        call mpas_pool_get_subpool(all_pools, 'diag_physics', diag_physics)

    end subroutine custom_pressure_diagnostics_setup


    !-----------------------------------------------------------------------
    !  routine custom_pressure_diagnostics_compute
    !
    !> \brief Compute custom pressure-level diagnostics before output is written
    !
    !-----------------------------------------------------------------------
    subroutine custom_pressure_diagnostics_compute()

        use mpas_atm_diagnostics_utils, only : MPAS_field_will_be_written

        implicit none

        logical :: need_any_diags

        need_any_diags = .false.

        need_ta    = MPAS_field_will_be_written('ta')
        need_ua    = MPAS_field_will_be_written('ua')
        need_va    = MPAS_field_will_be_written('va')
        need_wa    = MPAS_field_will_be_written('wa')
        need_rhoa  = MPAS_field_will_be_written('rhoa')
        need_qv    = MPAS_field_will_be_written('qv_level')
        need_qi    = MPAS_field_will_be_written('qi_level')
        need_qs    = MPAS_field_will_be_written('qs_level')
        need_qr    = MPAS_field_will_be_written('qr_level')
        need_qc    = MPAS_field_will_be_written('qc_level')
        need_qg    = MPAS_field_will_be_written('qg_level')
        need_nc    = MPAS_field_will_be_written('nc_level')
        need_nr    = MPAS_field_will_be_written('nr_level')
        need_gpsm  = MPAS_field_will_be_written('gpsm')

        need_cloud_fallspeed   = MPAS_field_will_be_written('cloud_fallspeed_level')
        need_rain_fallspeed    = MPAS_field_will_be_written('rain_fallspeed_level')
        need_ice_fallspeed     = MPAS_field_will_be_written('ice_fallspeed_level')
        need_snow_fallspeed    = MPAS_field_will_be_written('snow_fallspeed_level')
        need_graupel_fallspeed = MPAS_field_will_be_written('graupel_fallspeed_level')

        need_any_diags = need_ta .or. need_ua .or. need_va .or. need_wa .or. need_rhoa .or. &
                         need_qv .or. need_qi .or. need_qs .or. need_qr .or. need_qc .or. need_qg .or. &
                         need_nc .or. need_nr .or. need_gpsm .or. &
                         need_cloud_fallspeed .or. need_rain_fallspeed .or. need_ice_fallspeed .or. &
                         need_snow_fallspeed .or. need_graupel_fallspeed

        if (need_any_diags) then
            call interp_custom_pressure_diagnostics(mesh, state, 1, diag)
        end if

    end subroutine custom_pressure_diagnostics_compute


    !==================================================================================================
    subroutine interp_custom_pressure_diagnostics(mesh, state, time_lev, diag)
    !==================================================================================================

       !input arguments:
        type (mpas_pool_type), intent(in)  :: mesh
        type (mpas_pool_type), intent(in) :: state
        integer, intent(in) :: time_lev

       !inout arguments:
        type (mpas_pool_type), intent(inout) :: diag

       !local variables:
        integer :: iCell, k, kk
        integer, pointer :: nCells, nVertLevels, nLevel
        integer :: nVertLevelsP1
        integer, pointer :: index_qv, index_qc, index_qr, index_qi, index_qs, index_qg, index_nc, index_nr

        real (kind=RKIND), dimension(:,:), pointer :: exner, height
        real (kind=RKIND), dimension(:,:), pointer :: pressure_b, pressure_p
        real (kind=RKIND), dimension(:,:), pointer :: theta_m, vvel
        real (kind=RKIND), dimension(:,:), pointer :: umeridional, uzonal, rho
        real (kind=RKIND), dimension(:,:,:), pointer :: scalars
        real (kind=RKIND), dimension(:,:), pointer :: cloud_fallspeed, rain_fallspeed, ice_fallspeed, &
                                                       snow_fallspeed, graupel_fallspeed

        real (kind=RKIND), dimension(:), pointer :: level
        real (kind=RKIND), dimension(:,:), pointer :: ta, ua, va, wa, rhoa
        real (kind=RKIND), dimension(:,:), pointer :: qv_out, qi_out, qs_out, qr_out, qc_out, qg_out
        real (kind=RKIND), dimension(:,:), pointer :: nc_out, nr_out, gpsm
        real (kind=RKIND), dimension(:,:), pointer :: cloud_fallspeed_out, rain_fallspeed_out, ice_fallspeed_out, &
                                                       snow_fallspeed_out, graupel_fallspeed_out

        real (kind=RKIND), dimension(:,:), allocatable :: pressure, pressure2, temperature, heightAGL
        real (kind=RKIND) :: w1, w2, z0, z1, z2

       !local interpolated fields:
        real (kind=RKIND), dimension(:,:), allocatable :: field_in, press_in
        real (kind=RKIND), dimension(:,:), allocatable :: field_interp, press_interp

       !--------------------------------------------------------------------------------------------------

        call mpas_pool_get_dimension(mesh, 'nCells', nCells)
        call mpas_pool_get_dimension(mesh, 'nVertLevels', nVertLevels)
        call mpas_pool_get_dimension(mesh, 'level', nLevel)
        call mpas_pool_get_dimension(state, 'index_qv', index_qv)
        call mpas_pool_get_dimension(state, 'index_qc', index_qc)
        call mpas_pool_get_dimension(state, 'index_qr', index_qr)
        call mpas_pool_get_dimension(state, 'index_qi', index_qi)
        call mpas_pool_get_dimension(state, 'index_qs', index_qs)
        call mpas_pool_get_dimension(state, 'index_qg', index_qg)
        call mpas_pool_get_dimension(state, 'index_nc', index_nc)
        call mpas_pool_get_dimension(state, 'index_nr', index_nr)

        nVertLevelsP1 = nVertLevels + 1

        call mpas_pool_get_array(mesh, 'zgrid', height)
        call mpas_pool_get_array(state, 'w', vvel, time_lev)
        call mpas_pool_get_array(state, 'theta_m', theta_m, time_lev)
        call mpas_pool_get_array(state, 'scalars', scalars, time_lev)

        call mpas_pool_get_array(diag, 'exner', exner)
        call mpas_pool_get_array(diag, 'pressure_base', pressure_b)
        call mpas_pool_get_array(diag, 'pressure_p', pressure_p)
        call mpas_pool_get_array(diag, 'uReconstructZonal', uzonal)
        call mpas_pool_get_array(diag, 'uReconstructMeridional', umeridional)
        call mpas_pool_get_array(diag, 'rho', rho)

        call mpas_pool_get_array(diag_physics, 'cloud_fallspeed', cloud_fallspeed)
        call mpas_pool_get_array(diag_physics, 'rain_fallspeed', rain_fallspeed)
        call mpas_pool_get_array(diag_physics, 'ice_fallspeed', ice_fallspeed)
        call mpas_pool_get_array(diag_physics, 'snow_fallspeed', snow_fallspeed)
        call mpas_pool_get_array(diag_physics, 'graupel_fallspeed', graupel_fallspeed)

        call mpas_pool_get_array(diag, 'level', level)
        call mpas_pool_get_array(diag, 'ta', ta)
        call mpas_pool_get_array(diag, 'ua', ua)
        call mpas_pool_get_array(diag, 'va', va)
        call mpas_pool_get_array(diag, 'wa', wa)
        call mpas_pool_get_array(diag, 'rhoa', rhoa)
        call mpas_pool_get_array(diag, 'qv_level', qv_out)
        call mpas_pool_get_array(diag, 'qi_level', qi_out)
        call mpas_pool_get_array(diag, 'qs_level', qs_out)
        call mpas_pool_get_array(diag, 'qr_level', qr_out)
        call mpas_pool_get_array(diag, 'qc_level', qc_out)
        call mpas_pool_get_array(diag, 'qg_level', qg_out)
        call mpas_pool_get_array(diag, 'nc_level', nc_out)
        call mpas_pool_get_array(diag, 'nr_level', nr_out)
        call mpas_pool_get_array(diag, 'gpsm', gpsm)
        call mpas_pool_get_array(diag, 'cloud_fallspeed_level', cloud_fallspeed_out)
        call mpas_pool_get_array(diag, 'rain_fallspeed_level', rain_fallspeed_out)
        call mpas_pool_get_array(diag, 'ice_fallspeed_level', ice_fallspeed_out)
        call mpas_pool_get_array(diag, 'snow_fallspeed_level', snow_fallspeed_out)
        call mpas_pool_get_array(diag, 'graupel_fallspeed_level', graupel_fallspeed_out)

        if (.not. allocated(pressure)    ) allocate(pressure(nVertLevels, nCells))
        if (.not. allocated(pressure2)   ) allocate(pressure2(nVertLevelsP1, nCells))
        if (.not. allocated(temperature) ) allocate(temperature(nVertLevels, nCells))
        if (.not. allocated(heightAGL)   ) allocate(heightAGL(nVertLevelsP1, nCells))

        ! Pressure levels are hardcoded here (Pa), matching the 25 user-specified
        ! levels. Kept in Pa throughout (not hPa) to match the "level" variable's
        ! declared units and avoid any pressure-unit mismatch between the target
        ! levels and the model's native pressure field.
        level(1)  = 100.0_RKIND
        level(2)  = 500.0_RKIND
        level(3)  = 1000.0_RKIND
        level(4)  = 2000.0_RKIND
        level(5)  = 3000.0_RKIND
        level(6)  = 5000.0_RKIND
        level(7)  = 7000.0_RKIND
        level(8)  = 10000.0_RKIND
        level(9)  = 15000.0_RKIND
        level(10) = 20000.0_RKIND
        level(11) = 25000.0_RKIND
        level(12) = 30000.0_RKIND
        level(13) = 40000.0_RKIND
        level(14) = 50000.0_RKIND
        level(15) = 60000.0_RKIND
        level(16) = 70000.0_RKIND
        level(17) = 75000.0_RKIND
        level(18) = 80000.0_RKIND
        level(19) = 85000.0_RKIND
        level(20) = 87500.0_RKIND
        level(21) = 90000.0_RKIND
        level(22) = 92500.0_RKIND
        level(23) = 95000.0_RKIND
        level(24) = 97500.0_RKIND
        level(25) = 100000.0_RKIND

       !total pressure at mass points (Pa):
        do iCell = 1, nCells
        do k = 1, nVertLevels
           pressure(k,iCell) = pressure_p(k,iCell) + pressure_b(k,iCell)
        enddo
        enddo

       !total pressure at vertical-velocity (interface) points, by linear
       !interpolation/extrapolation of mass-point pressure in log space
       !(mirrors mpas_isobaric_diagnostics.F's pressure2 calculation):
        k = nVertLevelsP1
        do iCell = 1, nCells
           z0 = height(k,iCell)
           z1 = 0.5*(height(k,iCell)+height(k-1,iCell))
           z2 = 0.5*(height(k-1,iCell)+height(k-2,iCell))
           w1 = (z0-z2)/(z1-z2)
           w2 = 1.-w1
           pressure2(k,iCell) = exp(w1*log(pressure(k-1,iCell))+w2*log(pressure(k-2,iCell)))
        enddo
        do k = 2, nVertLevels
        do iCell = 1, nCells
           w1 = (height(k,iCell)-height(k-1,iCell)) / (height(k+1,iCell)-height(k-1,iCell))
           w2 = (height(k+1,iCell)-height(k,iCell)) / (height(k+1,iCell)-height(k-1,iCell))
           pressure2(k,iCell) = exp(w1*log(pressure(k,iCell))+w2*log(pressure(k-1,iCell)))
        enddo
        enddo
        k = 1
        do iCell = 1, nCells
           z0 = height(k,iCell)
           z1 = 0.5*(height(k,iCell)+height(k+1,iCell))
           z2 = 0.5*(height(k+1,iCell)+height(k+2,iCell))
           w1 = (z0-z2)/(z1-z2)
           w2 = 1.-w1
           pressure2(k,iCell) = exp(w1*log(pressure(k,iCell))+w2*log(pressure(k+1,iCell)))
        enddo

       !height above the surface (AGL) at interface levels:
        do iCell = 1, nCells
        do k = 1, nVertLevelsP1
           heightAGL(k,iCell) = height(k,iCell) - height(1,iCell)
        enddo
        enddo

        if (need_ta) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
                temperature(k,iCell) = (theta_m(k,iCell)/(1._RKIND+rvord*scalars(index_qv,k,iCell)))*exner(k,iCell)
            enddo
            enddo
        end if

       !target pressure levels, shared by every variable (Pa):
        if (.not. allocated(press_interp)) allocate(press_interp(nCells, nLevel))
        do iCell = 1, nCells
        do k = 1, nLevel
           press_interp(iCell,k) = level(k)
        enddo
        enddo

       !----------------------------------------------------------------
       !mass-point fields (nVertLevels): ta, ua, va, rhoa, qv, qi, qs, qr, qc, qg, nc, nr
       !----------------------------------------------------------------
        if (.not. allocated(press_in)) allocate(press_in(nCells, nVertLevels))
        do iCell = 1, nCells
        do k = 1, nVertLevels
           kk = nVertLevels+1-k
           press_in(iCell,kk) = pressure(k,iCell)
        enddo
        enddo

        if (.not. allocated(field_in))     allocate(field_in(nCells, nVertLevels))
        if (.not. allocated(field_interp)) allocate(field_interp(nCells, nLevel))

        if (need_ta) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = temperature(k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            ta(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_ua) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = uzonal(k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            ua(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_va) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = umeridional(k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            va(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_rhoa) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = rho(k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            rhoa(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_qv) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = scalars(index_qv,k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            qv_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_qi) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = scalars(index_qi,k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            qi_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_qs) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = scalars(index_qs,k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            qs_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_qr) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = scalars(index_qr,k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            qr_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_qc) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = scalars(index_qc,k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            qc_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_qg) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = scalars(index_qg,k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            qg_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_nc) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = scalars(index_nc,k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            nc_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_nr) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = scalars(index_nr,k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            nr_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_cloud_fallspeed) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = cloud_fallspeed(k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            cloud_fallspeed_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_rain_fallspeed) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = rain_fallspeed(k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            rain_fallspeed_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_ice_fallspeed) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = ice_fallspeed(k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            ice_fallspeed_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_snow_fallspeed) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = snow_fallspeed(k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            snow_fallspeed_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (need_graupel_fallspeed) then
            do iCell = 1, nCells
            do k = 1, nVertLevels
               kk = nVertLevels+1-k
               field_in(iCell,kk) = graupel_fallspeed(k,iCell)
            enddo
            enddo
            call interp_tofixed_pressure(nCells,nVertLevels,nLevel,press_in,field_in,press_interp,field_interp)
            graupel_fallspeed_out(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
        end if

        if (allocated(field_in)) deallocate(field_in)
        if (allocated(press_in)) deallocate(press_in)

       !----------------------------------------------------------------
       !interface-point fields (nVertLevelsP1): wa, gpsm
       !----------------------------------------------------------------
        if (need_wa .or. need_gpsm) then
            if (.not. allocated(press_in)) allocate(press_in(nCells, nVertLevelsP1))
            do iCell = 1, nCells
            do k = 1, nVertLevelsP1
               kk = nVertLevelsP1+1-k
               press_in(iCell,kk) = pressure2(k,iCell)
            enddo
            enddo

            if (.not. allocated(field_in)) allocate(field_in(nCells, nVertLevelsP1))

            if (need_wa) then
                do iCell = 1, nCells
                do k = 1, nVertLevelsP1
                   kk = nVertLevelsP1+1-k
                   field_in(iCell,kk) = vvel(k,iCell)
                enddo
                enddo
                call interp_tofixed_pressure(nCells,nVertLevelsP1,nLevel,press_in,field_in,press_interp,field_interp)
                wa(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
            end if

            if (need_gpsm) then
                do iCell = 1, nCells
                do k = 1, nVertLevelsP1
                   kk = nVertLevelsP1+1-k
                   field_in(iCell,kk) = heightAGL(k,iCell)
                enddo
                enddo
                call interp_tofixed_pressure(nCells,nVertLevelsP1,nLevel,press_in,field_in,press_interp,field_interp)
                gpsm(1:nLevel,1:nCells) = transpose(field_interp(1:nCells,1:nLevel))
            end if

            if (allocated(field_in)) deallocate(field_in)
            if (allocated(press_in)) deallocate(press_in)
        end if

        if (allocated(field_interp)) deallocate(field_interp)
        if (allocated(press_interp)) deallocate(press_interp)

    end subroutine interp_custom_pressure_diagnostics


   !==================================================================================================
    subroutine interp_tofixed_pressure(ncol,nlev_in,nlev_out,pres_in,field_in,pres_out,field_out)
   !==================================================================================================
   !  Identical algorithm to the routine of the same name in
   !  mpas_isobaric_diagnostics.F (linear interpolation in pressure, with
   !  edge-value extrapolation beyond the input column's pressure range).
   !  Duplicated here (rather than imported) to keep this module self-contained.

   !input arguments:
    integer,intent(in):: ncol,nlev_in,nlev_out

    real(kind=RKIND),intent(in),dimension(ncol,nlev_in) :: pres_in,field_in
    real(kind=RKIND),intent(in),dimension(ncol,nlev_out):: pres_out

   !output arguments:
    real(kind=RKIND),intent(out),dimension(ncol,nlev_out):: field_out

   !local variables:
    integer:: icol,k,kk
    integer:: kkstart,kount
    integer,dimension(ncol):: kupper

    real(kind=RKIND):: dpl,dpu

   !--------------------------------------------------------------------------------------------------

    do icol = 1, ncol
       kupper(icol) = 1
    enddo

    do k = 1, nlev_out

       kkstart = nlev_in
       do icol = 1, ncol
          kkstart = min0(kkstart,kupper(icol))
       enddo
       kount = 0

       do kk = kkstart, nlev_in-1
          do icol = 1, ncol
             if(pres_out(icol,k).gt.pres_in(icol,kk).and.pres_out(icol,k).le.pres_in(icol,kk+1)) then
                kupper(icol) = kk
                kount = kount + 1
             endif
          enddo

          if(kount.eq.ncol) then
             do icol = 1, ncol
                dpu = pres_out(icol,k) - pres_in(icol,kupper(icol))
                dpl = pres_in(icol,kupper(icol)+1) - pres_out(icol,k)
                field_out(icol,k) = (field_in(icol,kupper(icol))*dpl &
                                  + field_in(icol,kupper(icol)+1)*dpu)/(dpl + dpu)
             end do
             goto 35
           end if
       enddo

       do icol = 1, ncol
          if(pres_out(icol,k) .lt. pres_in(icol,1)) then
             field_out(icol,k) = field_in(icol,1)*pres_out(icol,k)/pres_in(icol,1)
          elseif(pres_out(icol,k) .gt. pres_in(icol,nlev_in)) then
             field_out(icol,k) = field_in(icol,nlev_in)
          else
             dpu = pres_out(icol,k) - pres_in(icol,kupper(icol))
             dpl = pres_in(icol,kupper(icol)+1) - pres_out(icol,k)
             field_out(icol,k) = (field_in(icol,kupper(icol))*dpl &
                               + field_in(icol,kupper(icol)+1)*dpu)/(dpl + dpu)
          endif
       enddo

    35 continue

    enddo

    end subroutine interp_tofixed_pressure

end module mpas_custom_pressure_diagnostics
