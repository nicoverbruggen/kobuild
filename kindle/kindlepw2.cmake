set(KINDLE_TRIPLE arm-kindlepw2-linux-gnueabi)
set(KINDLE_FLOAT_ABI softfp)
include("${CMAKE_CURRENT_LIST_DIR}/kindlehf.cmake")
# The PW2 sysroot's assert.h lacks the C11 static_assert macro used by Qt.
string(APPEND CMAKE_C_FLAGS_INIT " -Dstatic_assert=_Static_assert")
