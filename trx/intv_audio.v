// Sample the machine's 16-bit signed mix onto the host's 48 kHz audio clock.
// The mix is a level, updated on intv_clk. Both channels carry it. The word is
// copied one intv_clk after it is stored, so the clock that takes it does not
// tear the sample. Written for this port. GPL-3.0-or-later.
`timescale 1ns / 1ps
module intv_audio (
    input  wire               intv_clk,
    input  wire signed [15:0] sample,
    input  wire               mclk,
    input  wire               sample_en,
    output reg  signed [23:0] audio_l = 24'sd0,
    output reg  signed [23:0] audio_r = 24'sd0
);
    reg signed [15:0] hold = 16'sd0;
    reg signed [15:0] stable = 16'sd0;
    reg               t = 1'b0;
    reg [9:0]         div = 10'd0;
    // Publish about every 1024 clksys. The word is written, then the toggle
    // follows two clocks later, and the word is left alone until the next publish.
    always @(posedge intv_clk) begin
        hold <= sample;
        div  <= div + 10'd1;
        if (div == 10'd0) stable <= hold;
        if (div == 10'd2) t <= ~t;
    end

    (* ASYNC_REG = "TRUE" *) reg [2:0] ts = 3'b000;
    reg signed [15:0] cap = 16'sd0;
    always @(posedge mclk) begin
        ts <= {ts[1:0], t};
        if (ts[2] != ts[1]) cap <= stable;
        if (sample_en) begin
            audio_l <= {{8{cap[15]}}, cap};
            audio_r <= {{8{cap[15]}}, cap};
        end
    end
endmodule
