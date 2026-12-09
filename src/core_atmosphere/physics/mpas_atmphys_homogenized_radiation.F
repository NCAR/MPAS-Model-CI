!=================================================================================================================
 module mpas_atmphys_homogenized_radiation
 use mpas_kind_types
 use mpas_pool_routines
 use mpas_atmphys_constants
 use mpas_atmphys_utilities
 use mpas_io_units, only: mpas_new_unit, mpas_release_unit

 public:: init_timeFixed_radiation !added by RRB to read and interpolate
                                   !time mean and zonal mean radiative tendencies 

 contains

!=================================================================================================================
 subroutine init_timeFixed_radiation(mesh,tend_physics)
!=================================================================================================================

!This subroutine reads in a zonally symmetric radiative flux tendency 
!for aquaplanet simulations

!input arguments:
 type(mpas_pool_type),intent(in):: mesh

!inout arguments:
 type(mpas_pool_type),intent(inout):: tend_physics

!local pointers:
 integer, pointer:: nCells
 real(kind=RKIND),dimension(:),pointer:: latCell
 real(kind=RKIND),dimension(:,:),pointer:: rthratenlw,rthratensw 

 !variables used to read the time mean and zonal mean radiative
 !tendency
 real(kind=RKIND),dimension(:,:),allocatable:: swRadFlxInput(:,:),
                                               lwRadFlxInput(:,:) 
 real(kind=RKIND),dimension(:), allocatable :: latInput(:)
 real(kind=RKIND),dimension(:), allocatable :: hgtInput(:)
 integer :: latsiz, hgtsiz, istat, k, j
 character(len=256) :: latstr,levstr

 !variables for interpolation
 real(kind=RKIND):: lat,dlat,dlatCell

write(0,*)
write(0,*) '--- enter subroutine init_timeFixed_radiation:'

!read in arrays that hold the sw and lw radiative tendencies
 call mpas_pool_get_array(tend_physics, 'rthratenlw', rthratenlw)
 call mpas_pool_get_array(tend_physics, 'rthratensw', rthratensw)

!read in mesh latitude
 call mpas_pool_get_array(mesh,'latCell',latCell)

 !read in text file containing the latitude coordinate
 !First let's see how many levels we have (rows = levels)
 call mpas_log_write('reading latitude...')
 open(unit=31,file='lat.ZonalMeanTimeMean.120km',status='old')
 latsiz=0
 do
   read(31,'(a256)',iostat=istat) latstr
   if ( istat /= 0 )  exit
   latsiz = latsiz + 1
 end do
 close(31)
 call mpas_log_write(' no. of latitude points: $i',intArgs=(/latsiz/))
  
 ! allocate latitude array
 allocate(latInput(latsiz))

 !read latitude coordinate data
 open(unit=31,file='lat.ZonalMeanTimeMean.120km',status='unknown')
 do j = 1,latsiz
   read(31,*) latInput(j) 
 end do
 close(31)

 !repeat for the vertical grid
 open(unit=41,file='hgt.ZonalMeanTimeMean.120km',status='old')
 hgtsiz=0
 do
   read(41,'(a256)',iostat=istat) levstr
   if ( istat /= 0 )  exit
   hgtsiz = hgtsiz + 1
 end do
 close(41)
 call mpas_log_write(' no. of vertical levels: $i',intArgs=(/hgtsiz/))
  
 ! allocate latitude array
 allocate(hgtInput(hgtsiz))

 !read levels coordinate data
 open(unit=41,file='hgt.ZonalMeanTimeMean.120km',status='unknown')
 do k = 1,hgtsiz
   read(31,*) latInput(k) 
 end do
 close(41)

 !allocate arrays for the radiative fluxes
 allocate(swRadFlxInput(hgtsiz,latsiz))
 allocate(lwRadFlxInput(hgtsiz,latsiz))

 !read shortwave radiative fluxes 
 open(unit=51,file='rthratenlw.ZonalMeanTimeMean.120km',status='unknown')
 open(unit=61,file='rthratensw.ZonalMeanTimeMean.120km',status='unknown')
 do k = 1,hgtsiz
   read(51,*) swRadFlxInput(k,:) 
   read(61,*) lwRadFlxInput(k,:) 
 end do
 close(51)
 close(61)
 call mpas_log_write('done reading external file')
 call mpas_log_write('time to interpolate the radiative flux to the MPAS mesh')

 ! we assume that the input file is on the same vertical grid as
 ! the current simulation; this can be improved later on
 do k = 1,hgtsiz
   do iCell = 1,nCells
     lat = latCell(iCell)/degrad
     if(lat .gt. latInput(latsiz)) then
       i1 = latsiz
       i2 = latsiz
     elseif(lat .lt. latInput(1)) then
       i1 = 1
       i2 = 1
     else
       do i = 1, latsiz
         if(lat.ge.latInput(i) .and. lat.lt.latInput(i+1)) exit
       enddo
       i1 = i
       i2 = i+1
     endif

     dlat     = latInput(i2)-latInput(i1)
     dlatCell = lat-latInput(i1)
     if(dlat == 0.) then
         rthratenlw(k,iCell) = lwRadFlxInput(i1,k)
         rthratensw(k,iCell) = swRadFlxInput(i1,k)
     else
         rthratenlw(k,iCell) = rthratenlw(i1,k) &
                    + (rthratenlw(i2,k)-rthratenlw(i1,k))*dlatCell/dlat
         rthratenlw(k,iCell) = rthratensw(i1,k) &
                    + (rthratensw(i2,k)-rthratensw(i1,k))*dlatCell/dlat
     endif
   enddo
 enddo

 ! write(0,*) '--- end subroutine init_timeFixed_radiation'
 end subroutine init_timeFixed_radiation

!=================================================================================================================
 end module mpas_atmphys_homogenized_radiation
!=================================================================================================================
