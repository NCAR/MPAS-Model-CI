find_package(PFUNIT REQUIRED)

# Spline interpolation tests
add_pfunit_ctest(test_spline_interpolation
  TEST_SOURCES test_spline_interpolation.pf
  LINK_LIBRARIES mpas_testable_procedures
)
target_compile_options(test_spline_interpolation
  PRIVATE
    $<$<Fortran_COMPILER_ID:GNU>:-fbacktrace -ffree-line-length-none>
    $<$<Fortran_COMPILER_ID:Intel>:-traceback>
    $<$<Fortran_COMPILER_ID:IntelLLVM>:-traceback>
)

# WSM6 microphysics tests (built only when mpas_wsm6_procedures exists)
if(TARGET mpas_wsm6_procedures)
  add_pfunit_ctest(test_wsm6
    TEST_SOURCES test_wsm6.pf
    LINK_LIBRARIES mpas_wsm6_procedures
  )
  target_compile_options(test_wsm6
    PRIVATE
      $<$<Fortran_COMPILER_ID:GNU>:-fbacktrace -ffree-line-length-none>
      $<$<Fortran_COMPILER_ID:Intel>:-traceback>
      $<$<Fortran_COMPILER_ID:IntelLLVM>:-traceback>
  )
endif()
