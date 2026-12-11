// NTSC master clock for the Intellivision. The STIC counts on rising edges of clksys,
// 3.579545 MHz x 12 = 42.954545 MHz (945/22). cpu_clk is 100 MHz. The fifth MMCM
// (host/top.v: mmcm_sys, mmcm_ref, mmcm_pix, mmcm_ddr are the host's) makes
// 100 * 47.25 / 5 / 22 = 945/22 exactly. VCO 945 MHz.
//
// The clock keeps running while the machine is held, so the ROM loader still
// advances. It stops while the menu has paused a machine that is not held.
// Written for this port. GPL-3.0-or-later.
`timescale 1ns / 1ps
module intv_clk (
    input  wire cpu_clk,
    input  wire cpu_rst,
    input  wire hold,
    input  wire app_pause,
    output wire intv_clk,
    output wire locked
);
    wire fb, mmcm_out, mmcm_locked;
    MMCME2_BASE #(
        .CLKIN1_PERIOD(10.0),
        .DIVCLK_DIVIDE(5),
        .CLKFBOUT_MULT_F(47.250),
        .CLKOUT0_DIVIDE_F(22.0)
    ) mmcm_intv (
        .CLKIN1(cpu_clk), .CLKFBIN(fb), .CLKFBOUT(fb),
        .CLKOUT0(mmcm_out), .LOCKED(mmcm_locked), .RST(cpu_rst), .PWRDWN(1'b0),
        .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(),
        .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6(), .CLKFBOUTB()
    );

    (* ASYNC_REG = "TRUE" *) reg [1:0] hold_s = 2'b11;
    (* ASYNC_REG = "TRUE" *) reg [1:0] pause_s = 2'b00;
    wire clk_u;
    BUFG bufu (.I(mmcm_out), .O(clk_u));
    always @(posedge clk_u) begin
        hold_s  <= {hold_s[0], hold};
        pause_s <= {pause_s[0], app_pause};
    end
    // A stopped clock is a freeze, not a reset. Loading happens while held.
    wire run = ~pause_s[1] | hold_s[1];
    BUFGCE bufg (.I(mmcm_out), .CE(run), .O(intv_clk));

    (* ASYNC_REG = "TRUE" *) reg [2:0] lock_s = 3'b000;
    always @(posedge intv_clk) lock_s <= {lock_s[1:0], mmcm_locked};
    assign locked = lock_s[2];
endmodule
