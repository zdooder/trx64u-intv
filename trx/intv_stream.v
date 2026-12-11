// Byte stream from the register window (cpu_clk) into the machine's ioctl port
// (intv_clk). One accepted write of STREAM_DATA queues a byte. The machine sees
// ioctl_wr for one clksys. Index 0 also writes that byte into the system ROM.
// A full queue drops nothing: the window reports busy and the write is ignored.
// Written for this port. GPL-3.0-or-later.
`timescale 1ns / 1ps
module intv_stream (
    input  wire        cpu_clk,
    input  wire        cpu_rst,
    input  wire        we,
    input  wire [23:0] waddr,
    input  wire [7:0]  windex,
    input  wire        wdown,
    input  wire [7:0]  wdata,
    output wire        full,
    output wire        empty,
    input  wire        down_level,
    input  wire        intv_clk,
    output reg         ioctl_download = 1'b0,
    output reg         ioctl_wr = 1'b0,
    output reg  [7:0]  ioctl_index = 8'd0,
    output reg  [24:0] ioctl_addr = 25'd0,
    output reg  [7:0]  ioctl_dout = 8'd0,
    output reg         rom_we = 1'b0,
    output reg  [15:0] rom_waddr = 16'd0,
    output reg  [7:0]  rom_wdata = 8'd0
);
    localparam integer AW = 4;
    localparam integer DEPTH = 16;
    reg [40:0] mem [0:DEPTH-1];
    reg [AW:0] wbin = 0, rbin = 0;
    reg [AW:0] wgray = 0, rgray = 0;
    (* ASYNC_REG = "TRUE" *) reg [AW:0] wgray_s = 0, rgray_s = 0;
    (* ASYNC_REG = "TRUE" *) reg [AW:0] wgray_ss = 0, rgray_ss = 0;

    function [AW:0] gray;
        input [AW:0] b;
        begin
            gray = b ^ (b >> 1);
        end
    endfunction

    wire [AW:0] wbin_n = wbin + {{AW{1'b0}}, we && !full};
    assign full  = (wgray == {~rgray_ss[AW:AW-1], rgray_ss[AW-2:0]});
    assign empty = (wgray == rgray_ss);
    wire        q_empty = (rgray == wgray_ss);
    (* ASYNC_REG = "TRUE" *) reg [1:0] down_s = 2'b0;

    always @(posedge cpu_clk) begin
        rgray_s  <= rgray;
        rgray_ss <= rgray_s;
        if (we && !full)
            mem[wbin[AW-1:0]] <= {wdown, windex, waddr, wdata};
        wbin  <= cpu_rst ? {(AW+1){1'b0}} : wbin_n;
        wgray <= cpu_rst ? {(AW+1){1'b0}} : gray(wbin_n);
    end

    (* ASYNC_REG = "TRUE" *) reg [1:0] rst_s = 2'b11;
    reg rst_ss = 1'b1;
    wire [AW:0] rbin_n = rbin + {{AW{1'b0}}, !q_empty && !rst_ss};
    wire [40:0] slot = mem[rbin[AW-1:0]];

    always @(posedge intv_clk) begin
        wgray_s  <= wgray;
        wgray_ss <= wgray_s;
        down_s   <= {down_s[0], down_level};
        rst_s    <= {rst_s[0], cpu_rst};
        rst_ss   <= rst_s[1];
        ioctl_wr <= 1'b0;
        rom_we   <= 1'b0;
        if (rst_ss) begin
            ioctl_download <= 1'b0;
            rbin  <= {(AW+1){1'b0}};
            rgray <= {(AW+1){1'b0}};
        end else begin
            if (!q_empty) begin
                ioctl_download <= 1'b1;
                ioctl_index    <= slot[39:32];
                ioctl_addr     <= {1'b0, slot[31:8]};
                ioctl_dout     <= slot[7:0];
                ioctl_wr       <= slot[40];
                if (slot[40] && slot[39:32] == 8'd0) begin
                    rom_we    <= 1'b1;
                    rom_waddr <= slot[23:8];
                    rom_wdata <= slot[7:0];
                end
            end else
                ioctl_download <= down_s[1];
            rbin  <= rbin_n;
            rgray <= gray(rbin_n);
        end
    end
endmodule
