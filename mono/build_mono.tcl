# The Intellivision as a full bitstream of the XC7A50T. The host and layer2_intv are one design:
# no partition, no partial, no dependence on static_routed.dcp. Vivado's working directory is host/;
# nothing under host/ of the TRX64U tree is read. The host HDL is cores/intv/mono/host/.
#
#   TRX_BUILD     output directory under host/ (default build_mono_intv)
#   TRX_STOP      synth | place | route (default route, which also writes the bitstream)
#   TRX_FEATURES  host blocks: uci, jtag, streams (default jtag)
#   TRX_DEFS      extra Verilog defines, space separated
set part xc7a50tfgg484-1
set bdir build_mono_intv
if {[info exists ::env(TRX_BUILD)] && $::env(TRX_BUILD) ne ""} { set bdir $::env(TRX_BUILD) }
set stop route
if {[info exists ::env(TRX_STOP)] && $::env(TRX_STOP) ne ""} { set stop $::env(TRX_STOP) }
set fpga_type 2
set core ../vendor/icepi
source ../tools/vivado_lib.tcl
set common ../cores/common
set hd     ../cores/intv/mono/host
set iv     ../cores/intv
file mkdir $bdir
set ::trx_build $bdir
set ::env(TRX_MONO) 1

source $hd/gideon_vhdl.tcl
set trx_on {jtag}
if {[info exists ::env(TRX_FEATURES)] && $::env(TRX_FEATURES) ne ""} { set trx_on [split $::env(TRX_FEATURES) ", "] }
set defs {}
if {"uci" ni $trx_on}     { lappend defs NO_UCI }
if {"jtag" ni $trx_on}    { lappend defs NO_JTAG_DBG }
if {"streams" ni $trx_on} { lappend defs NO_STREAMS }
if {[info exists ::env(TRX_DEFS)]} { foreach d $::env(TRX_DEFS) { lappend defs $d } }
set defs [lsort -unique $defs]
set synth_defs {}
foreach d $defs { lappend synth_defs -verilog_define $d }
puts "=== intv mono: defines $defs"

create_project -in_memory -part $part
set_property target_language Verilog [current_project]
set_msg_config -id {Project 1-486} -new_severity INFO

trx_ip gt_hdmi xilinx.com:ip:gtwizard [list \
  CONFIG.identical_val_tx_line_rate {1.5} \
  CONFIG.identical_val_tx_reference_clock {150.000} \
  CONFIG.identical_val_rx_line_rate {1.5} \
  CONFIG.identical_val_rx_reference_clock {150.000} \
  CONFIG.identical_val_no_rx {true} \
  CONFIG.gt0_val {true} CONFIG.gt1_val {true} CONFIG.gt2_val {true} CONFIG.gt3_val {true} \
  CONFIG.gt0_val_tx_refclk {REFCLK0_Q0} CONFIG.gt1_val_tx_refclk {REFCLK0_Q0} \
  CONFIG.gt2_val_tx_refclk {REFCLK0_Q0} CONFIG.gt3_val_tx_refclk {REFCLK0_Q0} \
  CONFIG.gt0_val_encoding {None} CONFIG.gt0_val_tx_data_width {20} CONFIG.gt0_val_tx_int_datawidth {20} \
  CONFIG.gt0_val_txbuf_en {true} CONFIG.gt0_usesharedlogic {1} CONFIG.gt_val_drp {false} \
]

read_verilog -sv $hd/hdmi_gtp.v
read_verilog -sv [list {*}[glob $hd/hdmi_enc/*.sv] $hd/hdmi_enc/hdmi.v $core/hdmi/audio_sample_packet.sv $core/hdmi/audio_info_frame.sv \
  $core/hdmi/source_product_description_info_frame.sv]
read_verilog [list $hd/top.v $hd/vic_scaler.v $hd/pal_ram.v $hd/hdmi_out.v $hd/hdmi_timing.v $hd/mode_req.v $hd/cdce_mode.v $hd/tmds_rep.v $hd/mode_ctl.v $hd/c64u_keyboard.v $hd/bling_keyboard.v $hd/jtag_dbg.v $hd/ddr2_port.v $hd/ddr2_ctrl.v $hd/ddr2_lean.v $hd/cal_seq.v $hd/i2s_out.v $hd/trx_gain.v $hd/trx_tone.v $hd/portlock_clk.v $hd/esp_ctl.v $hd/ui_buttons.v \
  $hd/con_ring.v $hd/pktport_host.v $hd/app_i2c.v $hd/overlay.v $hd/usb_phy.v $common/iec_bus.v \
  $hd/cart_fill.v $common/trx_io.v $common/trx_sys.v $common/dma_win.v $hd/pix_layer.v $hd/av_rgb.v $hd/c64_text.v $common/trx_engine.v \
  $common/drv_dbg.v $hd/app_input.v $hd/rv_dbg.v $hd/bling_io.v $hd/case_leds.v $hd/reu_ddr_map.v $hd/dfx_decouple.v]
read_vhdl -library work $gvhdl

# layer2_intv becomes the module "layer2" that top.v instantiates. The source file is not edited.
set fh [open $iv/layer2_intv.v]; set txt [read $fh]; close $fh
set n [regsub {module layer2_intv } $txt {module layer2 } txt]
if {$n != 1} { error "layer2_intv.v: 'module layer2_intv ' not found exactly once" }
set fh [open $bdir/layer2_mono.v w]; puts -nonewline $fh $txt; close $fh

set iv_vhdl [list \
    $iv/rtl/base/base_pack.vhd \
    $iv/rtl/intv/cp1610_pack.vhd \
    $iv/rtl/intv/cp1610.vhd \
    $iv/rtl/intv/snd.vhd \
    $iv/rtl/intv/ivoice.vhd \
    $iv/rtl/intv/stic.vhd \
    $iv/rtl/intv/intv.vhd]
read_vhdl -vhdl2008 -library work $iv_vhdl
read_verilog [list \
    $iv/trx/intv_clk.v \
    $iv/trx/intv_regs.v \
    $iv/trx/intv_stream.v \
    $iv/trx/intv_mem.v \
    $iv/trx/intv_pad.v \
    $iv/trx/intv_audio.v \
    $iv/trx/intv_pixw.v \
    $bdir/layer2_mono.v]

read_verilog [list $common/av_port.v]

read_xdc $hd/ddr2_pins.xdc
read_xdc $hd/pins.xdc
read_xdc $hd/gtp_pins.xdc
read_xdc $hd/usb_pins.xdc

set incs [list $core $hd]
synth_design -top top -part $part -generic FPGA_TYPE=$fpga_type -include_dirs $incs {*}$synth_defs
report_utilization -file $bdir/utilization_synth.rpt
report_utilization -hierarchical -hierarchical_depth 8 -file $bdir/utilization_hier_synth.rpt
write_checkpoint -force $bdir/synth.dcp
puts "=== intv mono: synthesis done"
if {$stop eq "synth"} { return }

# the core's clock group (the cells exist after synthesis)
source $iv/core_timing.tcl
opt_design
opt_design -control_set_merge
trx_mtim_static   ;# T259 D31: tools/vivado_lib.tcl
write_checkpoint -force $bdir/opt.dcp
report_utilization -file $bdir/utilization_opt.rpt

proc impl_pass {place_dir} {
  global stop
  place_design -directive $place_dir
  phys_opt_design -directive AggressiveExplore
  if {$stop eq "place"} { return 1000.0 }
  route_design -directive Explore
  phys_opt_design -directive AggressiveExplore
  set p [get_timing_paths -setup -max_paths 1]
  if {[llength $p] == 0} { return 1000.0 }
  foreach d {AlternateReplication AggressiveFanoutOpt} {
    if {[get_property SLACK $p] >= 0} break
    phys_opt_design -directive $d
    set p [get_timing_paths -setup -max_paths 1]
    puts "=== post-route phys_opt $d: WNS [get_property SLACK $p] ns"
  }
  return [get_property SLACK $p]
}
set wns [impl_pass ExtraTimingOpt]
puts "=== impl pass 1 (ExtraTimingOpt): WNS $wns ns"
if {$wns < 0 && $stop eq "route"} {
  write_checkpoint -force $bdir/routed_pass1.dcp
  set best $wns
  set best_dcp $bdir/routed_pass1.dcp
  foreach dir {AltSpreadLogic_high} {
    open_checkpoint $bdir/opt.dcp
    set w [impl_pass $dir]
    puts "=== impl pass ($dir): WNS $w ns"
    if {$w > $best} {
      set best $w
      write_checkpoint -force $bdir/routed_alt.dcp
      set best_dcp $bdir/routed_alt.dcp
    }
    if {$w >= 0} { break }
  }
  open_checkpoint $best_dcp
  set wns $best
  puts "=== kept: $best_dcp (WNS $best ns)"
}
write_checkpoint -force $bdir/routed.dcp
report_utilization -file $bdir/utilization.rpt
report_utilization -hierarchical -hierarchical_depth 8 -file $bdir/utilization_hier.rpt
report_timing_summary -max_paths 5 -file $bdir/timing.rpt
report_route_status -file $bdir/route_status.rpt
puts "=== intv mono: WNS $wns ns"
if {$stop eq "route"} {
  if {$wns < 0} {
    puts "=== intv mono: timing failed, no bitstream"
  } else {
    write_bitstream -force $bdir/intv_mono.bit
    puts "=== bitstream: $bdir/intv_mono.bit [file size $bdir/intv_mono.bit] bytes"
  }
}
