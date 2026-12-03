cmake_minimum_required(VERSION 3.21)

project(mpas_unit_tests
  VERSION 0.1.0
  DESCRIPTION "Unit tests for standalone MPAS-Model procedures"
  LANGUAGES Fortran
)

# Build a small library from MPAS source files that have testable,
# standalone procedures with minimal dependencies.
# Add source files here as more tests are developed.
set(MPAS_SRC ${CMAKE_CURRENT_SOURCE_DIR}/../src)

add_library(mpas_testable_procedures)
target_sources(mpas_testable_procedures
  PRIVATE
    ${MPAS_SRC}/framework/mpas_kind_types.F
    ${MPAS_SRC}/operators/mpas_spline_interpolation.F
)
target_include_directories(mpas_testable_procedures
  INTERFACE ${CMAKE_CURRENT_BINARY_DIR}
)

# MPAS .F files are free-form Fortran with C preprocessor directives.
# gfortran treats .F as fixed-form by default, so we must override.
target_compile_options(mpas_testable_procedures
  PRIVATE
    $<$<Fortran_COMPILER_ID:GNU>:-cpp -ffree-form -fbacktrace -ffree-line-length-none>
    $<$<Fortran_COMPILER_ID:Intel>:-fpp -free -traceback>
    $<$<Fortran_COMPILER_ID:IntelLLVM>:-fpp -free -traceback>
)

# --- WSM6 microphysics (MMM-physics) ---------------------------------------
# mp_wsm6.F90 and its two helper modules live in the separate MMM-physics repo,
# which MPAS fetches through src/core_atmosphere/Externals.cfg. Use an existing
# checkout if MMM_PHYSICS_DIR is given (e.g. to test a fork or a branch);
# otherwise fetch the version that Externals.cfg pins, the same way MPAS does.
# These sources need no MPAS framework, MPI or netCDF.
option(MPAS_TEST_WSM6 "Build the WSM6 unit tests (fetches MMM-physics)" ON)
set(MMM_PHYSICS_DIR "" CACHE PATH "Existing MMM-physics checkout to test (default: fetch via Externals.cfg)")

if(MPAS_TEST_WSM6)
  set(MPAS_CORE_ATM ${MPAS_SRC}/core_atmosphere)
  if(NOT MMM_PHYSICS_DIR)
    set(MMM_PHYSICS_DIR ${MPAS_CORE_ATM}/physics/physics_mmm)
    if(NOT EXISTS ${MMM_PHYSICS_DIR}/mp_wsm6.F90)
      message(STATUS "Fetching MMM-physics through Externals.cfg")
      execute_process(
        COMMAND ${MPAS_CORE_ATM}/tools/manage_externals/checkout_externals
                --externals ${MPAS_CORE_ATM}/Externals.cfg
        WORKING_DIRECTORY ${MPAS_CORE_ATM}/physics
        RESULT_VARIABLE MMM_FETCH_RESULT
      )
      if(NOT MMM_FETCH_RESULT EQUAL 0)
        message(FATAL_ERROR "Could not fetch MMM-physics (checkout_externals failed)")
      endif()
    endif()
  endif()
  if(NOT EXISTS ${MMM_PHYSICS_DIR}/mp_wsm6.F90)
    message(FATAL_ERROR "mp_wsm6.F90 not found in MMM_PHYSICS_DIR=${MMM_PHYSICS_DIR}")
  endif()

  add_library(mpas_wsm6_procedures)
  target_sources(mpas_wsm6_procedures
    PRIVATE
      ${MPAS_CORE_ATM}/physics/ccpp_kind_types.F
      ${MMM_PHYSICS_DIR}/module_libmassv.F90
      ${MMM_PHYSICS_DIR}/mp_radar.F90
      ${MMM_PHYSICS_DIR}/mp_wsm6.F90
  )
  target_link_libraries(mpas_wsm6_procedures PUBLIC mpas_testable_procedures)
  target_include_directories(mpas_wsm6_procedures
    INTERFACE ${CMAKE_CURRENT_BINARY_DIR}
  )
  target_compile_options(mpas_wsm6_procedures
    PRIVATE
      $<$<Fortran_COMPILER_ID:GNU>:-cpp -ffree-form -fbacktrace -ffree-line-length-none>
      $<$<Fortran_COMPILER_ID:Intel>:-fpp -free -traceback>
      $<$<Fortran_COMPILER_ID:IntelLLVM>:-fpp -free -traceback>
  )
endif()

if(PROJECT_IS_TOP_LEVEL)
  include(CTest)
  enable_testing()
endif()

if(BUILD_TESTING)
  add_subdirectory(unit)
endif()
