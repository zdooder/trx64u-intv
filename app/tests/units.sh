# shellcheck shell=bash
# The units of intv. tests/coreapp/run.sh sources this file at its end, with every variable and
# function of the shared harness set; the test programs, sources and headers of this folder win
# over the shared ones for this app (CORE_TESTS, find_src, tpath).
TESTS_INTV="$ROOT/cores/intv/app/tests"
source "$TESTS_INTV/intv_drv.sh"
intv_drv_dir "$T/intvtab" || { echo "coreapp: the Intellivision driver table was not generated" >&2; exit 1; }
INTVLIB="$ROOT/cores/intv/app/lib"
INC_INTV=(-DTEST_APP_INTV=1 -I"$TESTS_INTV" -DGOLDEN_DIR=\"$TESTS_INTV/golden\" -I"$INTVLIB" -I"$T/intvtab/drv")
for i in "${INC[@]}"; do case "$i" in "-I$T/drv"|-DGOLDEN_DIR=*) ;; *) INC_INTV+=("$i") ;; esac; done
intvapp() { local INC=("${INC_INTV[@]}") CORE_TESTS="$TESTS_INTV" CA_APP=intv APPLIB="$INTVLIB"; "$@"; }
INTV="intv.cc intv_zip.cc intv_tinfl.c $BASEL"
intvapp run intv test_intv.cc desc_check.cc $INTV