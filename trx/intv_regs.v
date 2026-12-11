// Register block for the Intellivision large core. Bytes at the TRX window
// (host decode 0x101A0000). Written for this port. GPL-3.0-or-later.
//   000-003 ID        "INTV", byte 0 first
//   004 CAPS 0xC0     b6 page 6 (pixel layer), b7 RGB565
//   005 CAPS2 0x02    b1 BUILD is present
//   006 CONTRACT      2
//   008-00B BUILD     USR_ACCESS
//   010 IRQ_EN, 014 IRQ_CAUSE (W1C)   b7 page flip, b6 frame start
//   030-031 PIX_W R   192 (the stored line; the STIC window is 190, two pixels repeat)
//   032-033 BUF_LINES R  240
//   034-035 FRAME_LINES R
//   0A0 CTRL RW       b0 hold (reset 1)
//   0A4 STATUS R      b0 held
//   0B0-0B2 STREAM_ADDR RW  byte address, 24 bits, little endian
//   0B3 STREAM_INDEX RW     0 system image, 1 cartridge
//   0B4 STREAM_CTRL RW      b0 download
//   0B5 STREAM_DATA W       queue one byte and add 1 to STREAM_ADDR, ignored while busy
//   0B6 STREAM_STAT R       b0 busy (queue full), b1 queued (not empty yet)
//   0C0-0CB picture buffers, FB_BASE default 0x01D00000, FB_STRIDE default 0x00100000
//   0D0 ECS RW b0 (reset 0)
//   0D1 VOICE RW b0 (reset 1)
//   0D2 MAP RW  0 auto, 1..10 select fixed maps 0..9
//   0D3 FORMAT RW  0 auto, 1 raw, 2 Intellicart
//   0D4 SWAP RW b0 exchange the two hand controllers
//   page 6 forwarded to the host pixel layer
`timescale 1ns / 1ps
module intv_regs (
    input  wire        clk,
    input  wire        we,
    input  wire        re,
    input  wire [16:0] addr,
    input  wire [7:0]  wdata,
    output wire [7:0]  rdata,
    output wire        ack,
    output wire        irq,
    input  wire [31:0] build,
    output wire        px_we,
    output wire        px_re,
    input  wire [7:0]  px_rdata,
    input  wire        ev_vsync,
    input  wire        ev_flip,
    output wire        hold,
    output wire [31:0] fb_base,
    output wire [31:0] fb_stride,
    input  wire [7:0]  fb_latest,
    input  wire [7:0]  fb_seq,
    input  wire [15:0] fb_over,
    input  wire [15:0] fb_lines,
    output wire        ecs,
    output wire        voice,
    output wire [3:0]  map_code,
    output wire [1:0]  format,
    output wire        swap,
    output wire        stream_we,
    output wire [23:0] stream_addr,
    output wire [7:0]  stream_index,
    output wire        stream_down,
    output wire [7:0]  stream_data,
    input  wire        stream_full,
    input  wire        stream_queued
);
    localparam [31:0] ID = 32'h56544E49;
    reg [7:0] irq_en = 8'd0, cause = 8'd0, ctrl = 8'd1;
    reg [31:0] fbb_r = 32'h01D00000, fbs_r = 32'h00100000;
    reg [23:0] saddr = 24'd0;
    reg [7:0]  sindex = 8'd0;
    reg        sdown = 1'b0;
    reg        ecs_r = 1'b0, voice_r = 1'b1, swap_r = 1'b0;
    reg [3:0]  map_r = 4'd0;
    reg [1:0]  fmt_r = 2'd0;
    reg        swe = 1'b0;
    reg [7:0]  sdata = 8'd0;
    reg [7:0] q = 8'd0;
    reg       q_p6 = 1'b0, ack_r = 1'b0;
    reg [7:0]  l_a = 8'd0, l_b = 8'd0, l_q = 8'd0, n_a = 8'd0, n_b = 8'd0, n_q = 8'd0;
    reg [15:0] o_a = 16'd0, o_b = 16'd0, o_q = 16'd0, h_a = 16'd0, h_b = 16'd0, h_q = 16'd0;
    wire        win  = addr[16];
    wire  [3:0] page = addr[15:12];
    wire [11:0] off  = addr[11:0];
    wire  [7:0] ev   = {ev_flip, ev_vsync, 6'b000000};
    wire        hit  = we && !win && page == 4'h0;

    assign px_we = we & ~win & (page == 4'h6);
    assign px_re = re & ~win & (page == 4'h6);
    assign ack   = ack_r;
    assign irq   = |(irq_en & cause);
    assign rdata = q_p6 ? px_rdata : q;
    assign hold  = ctrl[0];
    assign fb_base = fbb_r;
    assign fb_stride = fbs_r;
    assign ecs = ecs_r;
    assign voice = voice_r;
    assign map_code = map_r;
    assign format = fmt_r;
    assign swap = swap_r;
    assign stream_we = swe;
    assign stream_addr = saddr;
    assign stream_index = sindex;
    assign stream_down = sdown;
    assign stream_data = sdata;

    always @(posedge clk) begin
        l_a <= fb_latest; l_b <= l_a; if (l_a == l_b) l_q <= l_b;
        n_a <= fb_seq;    n_b <= n_a; if (n_a == n_b) n_q <= n_b;
        o_a <= fb_over;   o_b <= o_a; if (o_a == o_b) o_q <= o_b;
        h_a <= fb_lines;  h_b <= h_a; if (h_a == h_b) h_q <= h_b;
        cause <= cause | ev;
        ack_r <= 1'b0;
        swe   <= 1'b0;
        if (swe) saddr <= saddr + 24'd1;
        if (re | we) ack_r <= 1'b1;
        q_p6 <= re && !win && page == 4'h6;

        if (hit) begin
            if (off == 12'h010) irq_en <= wdata;
            if (off == 12'h014) cause <= (cause & ~wdata) | ev;
            if (off == 12'h0A0) ctrl <= wdata;
            if (off == 12'h0B0) saddr[7:0]   <= wdata;
            if (off == 12'h0B1) saddr[15:8]  <= wdata;
            if (off == 12'h0B2) saddr[23:16] <= wdata;
            if (off == 12'h0B3) sindex <= wdata;
            if (off == 12'h0B4) sdown <= wdata[0];
            if (off == 12'h0B5 && !stream_full) begin
                sdata <= wdata;
                swe   <= 1'b1;
            end
            if (off == 12'h0C4) fbb_r[7:0]   <= wdata;
            if (off == 12'h0C5) fbb_r[15:8]  <= wdata;
            if (off == 12'h0C6) fbb_r[23:16] <= wdata;
            if (off == 12'h0C7) fbb_r[31:24] <= wdata;
            if (off == 12'h0C8) fbs_r[7:0]   <= wdata;
            if (off == 12'h0C9) fbs_r[15:8]  <= wdata;
            if (off == 12'h0CA) fbs_r[23:16] <= wdata;
            if (off == 12'h0CB) fbs_r[31:24] <= wdata;
            if (off == 12'h0D0) ecs_r <= wdata[0];
            if (off == 12'h0D1) voice_r <= wdata[0];
            if (off == 12'h0D2) map_r <= wdata[3:0];
            if (off == 12'h0D3) fmt_r <= wdata[1:0];
            if (off == 12'h0D4) swap_r <= wdata[0];
        end

        q <= 8'h00;
        if (!win && page == 4'h0) begin
            case (off)
                12'h000: q <= ID[7:0];
                12'h001: q <= ID[15:8];
                12'h002: q <= ID[23:16];
                12'h003: q <= ID[31:24];
                12'h004: q <= 8'hC0;
                12'h005: q <= 8'h02;
                12'h006: q <= 8'd2;
                12'h008: q <= build[7:0];
                12'h009: q <= build[15:8];
                12'h00A: q <= build[23:16];
                12'h00B: q <= build[31:24];
                12'h010: q <= irq_en;
                12'h014: q <= cause;
                12'h030: q <= 8'hC0;          // 192
                12'h031: q <= 8'd0;
                12'h032: q <= 8'hF0;          // 240
                12'h033: q <= 8'd0;
                12'h034: q <= h_q[7:0];
                12'h035: q <= h_q[15:8];
                12'h0A0: q <= ctrl;
                12'h0A4: q <= {7'b0, ctrl[0]};
                12'h0B0: q <= saddr[7:0];
                12'h0B1: q <= saddr[15:8];
                12'h0B2: q <= saddr[23:16];
                12'h0B3: q <= sindex;
                12'h0B4: q <= {7'b0, sdown};
                12'h0B6: q <= {6'b0, stream_queued, stream_full};
                12'h0C0: q <= l_q;
                12'h0C1: q <= n_q;
                12'h0C2: q <= o_q[7:0];
                12'h0C3: q <= o_q[15:8];
                12'h0C4: q <= fbb_r[7:0];
                12'h0C5: q <= fbb_r[15:8];
                12'h0C6: q <= fbb_r[23:16];
                12'h0C7: q <= fbb_r[31:24];
                12'h0C8: q <= fbs_r[7:0];
                12'h0C9: q <= fbs_r[15:8];
                12'h0CA: q <= fbs_r[23:16];
                12'h0CB: q <= fbs_r[31:24];
                12'h0D0: q <= {7'b0, ecs_r};
                12'h0D1: q <= {7'b0, voice_r};
                12'h0D2: q <= {4'b0, map_r};
                12'h0D3: q <= {6'b0, fmt_r};
                12'h0D4: q <= {7'b0, swap_r};
                default: ;
            endcase
        end
    end
endmodule
