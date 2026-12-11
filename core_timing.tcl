# Timing of the Intellivision core. A Tcl script, not an XDC file, and sourced by
# mono/build_mono.tcl AFTER synth_design (Vivado's XDC parser drops control
# commands; the cells exist only once synthesis has elaborated them).
#
# The machine runs on its own 42.954545 MHz clock (mmcm_intv: an MMCM on cpu_clk).
# It meets the host's clocks only in synchronisers and in toggles with stable data
# (cpu_clk: the register window and the stream; sys_clk: the key matrix; ui_clk:
# the DDR2 picture writer; mclk: the audio sample). The host's groups in
# mono/host/pins.xdc do not name this clock, so without a group of its own Vivado
# times it against sys_clk and cpu_clk with a ~45 ps edge requirement (route of
# 2026-12-10: WNS -9.211 ns, keys_s2 -> i_snd). Same pattern as cores/neogeo/core_timing.tcl.
set intv_clk [get_clocks -quiet -of_objects [get_pins -quiet -hierarchical -filter {NAME =~ *mmcm_intv/CLKOUT0}]]
if {[llength $intv_clk] == 0} {
  puts "=== intv: WARNING core_timing.tcl found no clock on mmcm_intv/CLKOUT0: the machine's clock is not a group of its own"
} else {
  puts "=== intv timing: the machine's clock $intv_clk is asynchronous to the host's clocks"
  set_clock_groups -asynchronous -group $intv_clk
}
