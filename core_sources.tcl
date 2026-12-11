# Out-of-context synthesis of the Intellivision partition. Sourced from host/ by host/core.tcl.
# Needs $part and $bdir. Sets l2_dcp.
# The machine VHDL is part of layer2_intv. The host working directory is host/.
set iv ../cores/intv
set l2_dcp [file join $bdir layer2_intv_ooc.dcp]
create_project -in_memory -part $part
set_property target_language Verilog [current_project]
set vhdl [list \
    $iv/rtl/base/base_pack.vhd \
    $iv/rtl/intv/cp1610_pack.vhd \
    $iv/rtl/intv/cp1610.vhd \
    $iv/rtl/intv/snd.vhd \
    $iv/rtl/intv/ivoice.vhd \
    $iv/rtl/intv/stic.vhd \
    $iv/rtl/intv/intv.vhd]
read_vhdl -vhdl2008 -library work $vhdl
read_verilog [list \
    $iv/trx/intv_clk.v \
    $iv/trx/intv_regs.v \
    $iv/trx/intv_stream.v \
    $iv/trx/intv_mem.v \
    $iv/trx/intv_pad.v \
    $iv/trx/intv_audio.v \
    $iv/trx/intv_pixw.v \
    $iv/layer2_intv.v]
synth_design -top layer2_intv -part $part -mode out_of_context
write_checkpoint -force $l2_dcp
report_utilization -file $bdir/utilization_intv_synth.rpt
close_project
puts "=== intv: layer2 synthesized out of context ($l2_dcp)"
