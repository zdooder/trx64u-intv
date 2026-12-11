// Sample the machine's 16-bit signed mix onto the host's 24-bit audio path.
// intv_clk is 42.954545 MHz; one publish about every 895 clocks (~48 kHz). The
// word is scaled by 128 (neo_audio pattern) so the host gain stage hears a normal
// level. Both channels carry the mono mix. GPL-3.0-or-later.
`timescale 1ns / 1ps
module intv_audio (
    input  wire               intv_clk,
    input  wire signed [15:0] sample,
    input  wire               hold,
    input  wire               mclk,
    output reg  signed [23:0] audio_l = 24'sd0,
    output reg  signed [23:0] audio_r = 24'sd0
);
    localparam integer PERIOD = 895; // 42954545 / 48000

    reg [9:0] cnt = 10'd0;
    reg signed [23:0] word = 24'sd0;
    reg               tgl = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg [2:0] ts = 3'b000;
    reg signed [15:0] sample_q = 16'sd0;

    always @(posedge intv_clk) begin
        sample_q <= sample;
        if (cnt >= PERIOD - 1) begin
            cnt <= 10'd0;
            if (hold)
                word <= 24'sd0;
            else if (sample_q == sample)
                word <= {{1{sample[15]}}, sample, 7'd0};
            tgl <= ~tgl;
        end else
            cnt <= cnt + 10'd1;
    end

    always @(posedge mclk) begin
        ts <= {ts[1:0], tgl};
        if (ts[2] != ts[1]) begin
            audio_l <= word;
            audio_r <= word;
        end
    end
endmodule