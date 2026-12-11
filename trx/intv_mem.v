// System ROM and cartridge RAM for the Intellivision. Replaces the MiST SDRAM.
// The CPU presents a word address and samples the registered word many clocks later
// (one bus phase is 48 clksys cycles), so a synchronous read is in time.
//
// System image, 36 KiB, even byte is the high half of the word (the loader's order).
// Cartridge, 64 KiB (32K words). cart_addr[15] is the upper half of the VHDL's
// 128 KiB window and reads as 0xFFFF. A write is the download byte strobe cart_dm;
// the upstream core does not drive cart_dm for a CPU write.
// Written for this port. GPL-3.0-or-later.
`timescale 1ns / 1ps
module intv_mem (
    input  wire        clk,
    input  wire        rom_we,
    input  wire [15:0] rom_waddr,
    input  wire [7:0]  rom_wdata,
    input  wire [15:0] rom_ar,
    output reg  [15:0] rom_in = 16'hFFFF,
    input  wire [15:0] cart_addr,
    input  wire [15:0] cart_din,
    input  wire [1:0]  cart_dm,
    output reg  [15:0] cart_in = 16'hFFFF
);
    localparam integer ROM_WORDS = 18432; // 36 KiB
    (* ram_style = "block" *) reg [7:0] rom_h [0:ROM_WORDS-1];
    (* ram_style = "block" *) reg [7:0] rom_l [0:ROM_WORDS-1];
    (* ram_style = "block" *) reg [7:0] cart_h [0:32767];
    (* ram_style = "block" *) reg [7:0] cart_l [0:32767];

    wire [14:0] rom_word = rom_waddr[15:1];
    wire        rom_hit  = rom_waddr < 16'd36864;
    wire [14:0] cart_word = cart_addr[14:0];

    always @(posedge clk) begin
        if (rom_we && rom_hit) begin
            if (rom_waddr[0]) rom_l[rom_word] <= rom_wdata;
            else              rom_h[rom_word] <= rom_wdata;
        end
        if (rom_ar < ROM_WORDS)
            rom_in <= {rom_h[rom_ar[14:0]], rom_l[rom_ar[14:0]]};
        else
            rom_in <= 16'hFFFF;

        if (cart_dm[1]) cart_h[cart_word] <= cart_din[15:8];
        if (cart_dm[0]) cart_l[cart_word] <= cart_din[7:0];
        if (cart_addr[15])
            cart_in <= 16'hFFFF;
        else
            cart_in <= {cart_h[cart_word], cart_l[cart_word]};
    end
endmodule
