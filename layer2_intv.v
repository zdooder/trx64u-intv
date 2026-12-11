// Intellivision large core, contract 2. Ports match cores/null/layer2_null.v.
// The shell answers the TRX window with ID INTV, runs intv_core, and writes its picture
// through the DDR2 frame writer. The null-core raster still runs so the scaler locks.
// Unused outputs sit at the host decoupler idle value. Every received clock has a
// register load (HDPR-72).
`timescale 1ns / 1ps
module layer2_intv (
    input  wire IEC_ATN_I,
    output wire IEC_ATN_O,
    input  wire IEC_CLOCK_I,
    output wire IEC_CLOCK_O,
    input  wire IEC_DATA_I,
    output wire IEC_DATA_O,
    output wire SLOT_ADDRDIR,
    output wire SLOT_ADDROEn,
    output wire SLOT_BA,
    input  wire [7:0] SLOT_DATA,
    output wire SLOT_DATADIR,
    output wire SLOT_DATAOEn,
    input  wire SLOT_DMAn,
    output wire SLOT_DOTCLK,
    input  wire SLOT_EXROMn,
    input  wire SLOT_GAMEn,
    output wire SLOT_IO1n,
    output wire SLOT_IO2n,
    input  wire SLOT_IRQn,
    input  wire SLOT_NMIn,
    output wire SLOT_PHI2,
    output wire SLOT_ROMHn,
    output wire SLOT_ROMLn,
    input  wire SLOT_RST_I,
    output wire [15:0] ap_addr,
    input  wire ap_gnt,
    output wire ap_req,
    output wire [7:0] ap_wdata,
    input  wire app_cart_force_tgl,
    input  wire app_cart_kill_tgl,
    input  wire app_pause,
    input  wire [5:0] app_s2,
    input  wire app_stop,
    output wire signed [23:0] audio_l,
    output wire signed [23:0] audio_r,
    input  wire audio_sample_en,
    input  wire [7:0] bus_m_s2,
    output wire c64_atn_o,
    output wire c64_ce,
    output wire c64_clk_o,
    output wire c64_data_o,
    input  wire c64_freeze,
    input  wire c64_gclk,
    input  wire c64_halt_req,
    output wire c64_halted,
    input  wire [4:0] c64_joy1,
    input  wire [4:0] c64_joy2,
    input  wire [63:0] c64_keys,
    output wire [4:0] c64_leds,
    input  wire c64_restore,
    output wire [26:0] c_addr,
    output wire [2:0] c_cmd,
    output wire c_en,
    input  wire [127:0] c_rd_data,
    input  wire c_rd_valid,
    input  wire c_rdy,
    output wire [127:0] c_wdf_data,
    output wire [15:0] c_wdf_mask,
    input  wire c_wdf_rdy,
    output wire c_wdf_wren,
    output wire cart_active,
    input  wire [7:0] cart_type_s2,
    input  wire core_reset_req,
    input  wire cpu_clk,
    input  wire cpu_rst,
    input  wire [9:0] cram_addr,
    output wire [3:0] cram_rdata,
    output wire cw_ack,
    input  wire [16:0] cw_addr,
    output wire cw_irq,
    output wire [7:0] cw_rdata,
    input  wire cw_re,
    input  wire [7:0] cw_wdata,
    input  wire cw_we,
    output wire [7:0] d7ff_data,
    output wire d7ff_ev,
    input  wire [23:0] dbg_addr,
    output wire dbg_ev,
    output wire dbg_own,
    input  wire dbg_re,
    output wire dbg_stop,
    input  wire dbg_trx_sel,
    input  wire [31:0] dbg_wdata,
    input  wire dbg_we,
    input  wire [63:0] ddr_cal,
    input  wire ddr_calib,
    input  wire [15:0] dma_addr,
    input  wire dma_bus,
    output wire dma_done_tgl,
    output wire [7:0] dma_rdata_q,
    input  wire dma_req_tgl,
    input  wire dma_rom,
    input  wire [7:0] dma_wdata,
    input  wire dma_we,
    output wire [255:0] drive_dbg,
    output wire [2:0] drive_leds_n,
    output wire [25:0] drv_addr,
    output wire [3:0] drv_be,
    input  wire drv_c64_rst_n,
    input  wire drv_c64_stop,
    output wire drv_clk_o,
    output wire drv_data_o,
    input  wire [127:0] drv_done_rdata,
    input  wire drv_done_tgl,
    input  wire [1:0] drv_halt_s,
    output wire drv_io_ack,
    input  wire [23:0] drv_io_addr,
    output wire drv_io_nc,
    input  wire drv_io_rd,
    output wire [7:0] drv_io_rdata,
    input  wire [7:0] drv_io_wdata,
    input  wire drv_io_wr,
    input  wire drv_t16,
    input  wire drv_t1k,
    input  wire drv_t4,
    output wire drv_tgl,
    output wire [31:0] drv_wdata,
    output wire drv_we,
    output wire [26:0] e_addr,
    output wire [2:0] e_cmd,
    output wire e_en,
    input  wire e_rd_valid,
    input  wire e_rdy,
    output wire [127:0] e_wdf_data,
    output wire [15:0] e_wdf_mask,
    output wire e_wdf_wren,
    output wire gate_frz,
    output wire gcr_io_ack,
    input  wire [23:0] gcr_io_addr,
    output wire gcr_io_nc,
    input  wire gcr_io_rd,
    output wire [7:0] gcr_io_rdata,
    input  wire [7:0] gcr_io_wdata,
    input  wire gcr_io_wr,
    input  wire iec_port_off,
    input  wire iec_rst_n_cpu,
    input  wire [4:0] machine_ctl,
    input  wire [1:0] mc_halt_s,
    input  wire mclk,
    input  wire mclk_rst,
    output wire [3:0] pix_color,
    output wire [9:0] pix_x,
    output wire [8:0] pix_y,
    input  wire [15:0] port_addr,
    input  wire port_req,
    input  wire port_rom,
    input  wire [7:0] port_wdata,
    input  wire port_we,
    input  wire px_ev_flip,
    input  wire px_ev_vsync,
    input  wire [7:0] px_rdata,
    output wire px_re,
    output wire px_we,
    output wire [7:0] ram_rdata,
    output wire [23:0] reu_cmd_addr,
    input  wire reu_cmd_ready,
    output wire reu_cmd_valid,
    output wire reu_cmd_we,
    input  wire [15:0] reu_rdata,
    input  wire reu_rdata_valid,
    input  wire [3:0] reu_s2,
    output wire [15:0] reu_wdata,
    output wire [1:0] reu_wdata_we,
    input  wire sid2x_clk,
    input  wire [15:0] sid_base,
    input  wire [3:0] sid_digi,
    input  wire [31:0] sid_gains,
    input  wire [31:0] sid_gains2,
    input  wire [4:0] sid_lv_addr,
    output wire [7:0] sid_lv_data,
    input  wire [15:0] sid_mask,
    input  wire [1:0] sid_res,
    input  wire [2:0] sid_split,
    input  wire [1:0] sid_waves,
    input  wire [11:0] sidcv_addr,
    input  wire [7:0] sidcv_wdata,
    input  wire sidcv_we,
    output wire [15:0] slot_a,
    output wire slot_ahi_t,
    output wire [7:0] slot_d_o,
    output wire slot_d_t,
    output wire slot_rst_o,
    output wire slot_rw,
    input  wire smp_en,
    output wire [26:0] smp_f_addr,
    input  wire [31:0] smp_f_data,
    input  wire smp_f_done_tgl,
    output wire smp_f_tgl,
    input  wire [25:0] snp_addr,
    input  wire [3:0] snp_be,
    input  wire [7:0] snp_dack_tag,
    input  wire snp_rack,
    input  wire [7:0] snp_rack_tag,
    input  wire [31:0] snp_rdata,
    input  wire snp_req,
    input  wire snp_rwn,
    input  wire [7:0] snp_tag,
    input  wire [31:0] snp_wdata,
    input  wire stop_tgl,
    input  wire sys_clk,
    input  wire sys_rst,
    output wire [31:0] trx_j_rdata,
    output wire trx_j_rvalid,
    input  wire [7:0] turbo_en,
    input  wire [7:0] turbo_prefer,
    input  wire turbo_upd,
    output wire [15:0] tx_view,
    input  wire adc_bclk,
    input  wire adc_lrck,
    input  wire adc_sdo,
    input  wire c2n_motor_i,
    output wire c2n_motor_en,
    output wire c2n_motor_o,
    input  wire c2n_read_i,
    output wire c2n_read_en,
    output wire c2n_read_o,
    input  wire c2n_sense_i,
    output wire c2n_sense_o,
    input  wire c2n_write_i,
    output wire c2n_write_en,
    output wire c2n_write_o,
    input  wire [31:0] host_caps,
    input  wire [3:0] paddle_cmp_i,
    output wire paddle_adj_en,
    output wire paddle_adj_o,
    output wire paddle_dis_en,
    output wire paddle_dis_o,
    output wire [7:0] pp_data,
    output wire pp_eof,
    input  wire pp_grant,
    input  wire pp_ready,
    output wire pp_req,
    output wire pp_valid,
    output wire sid_sock1_n,
    output wire sid_sock2_n,
    output wire sid_sock_addr,
    input  wire ui_clk,
    input  wire ui_rst,
    input  wire [31:0] usr_access,
    input  wire [1:0] vmode_sys,
    output wire [9:0] win_cram_addr,
    output wire win_cram_use,
    output wire [15:0] win_port_addr,
    output wire win_port_rom,
    output wire win_port_use,
    output wire [7:0] win_port_wdata,
    output wire win_port_we
);

    wire hold, ecs, voice, swap, stream_we, stream_down, stream_full, stream_empty;
    wire [3:0] map_code;
    wire [1:0] format;
    wire [23:0] stream_addr;
    wire [7:0] stream_index, stream_data;
    wire [31:0] fb_base, fb_stride;
    wire [7:0] fb_latest, fb_seq;
    wire [15:0] fb_over, fb_lines;
    intv_regs regs (
        .hold(hold),
        .fb_base(fb_base), .fb_stride(fb_stride),
        .fb_latest(fb_latest), .fb_seq(fb_seq), .fb_over(fb_over), .fb_lines(fb_lines),
        .ecs(ecs), .voice(voice), .map_code(map_code), .format(format), .swap(swap),
        .stream_we(stream_we), .stream_addr(stream_addr), .stream_index(stream_index),
        .stream_down(stream_down), .stream_data(stream_data),
        .stream_full(stream_full), .stream_queued(~stream_empty),
        .clk(cpu_clk), .we(cw_we), .re(cw_re), .addr(cw_addr), .wdata(cw_wdata),
        .rdata(cw_rdata), .ack(cw_ack), .irq(cw_irq),
        .build(usr_access), .px_we(px_we), .px_re(px_re), .px_rdata(px_rdata),
        .ev_vsync(px_ev_vsync), .ev_flip(px_ev_flip)
    );

    wire intv_clk, intv_locked;
    intv_clk clkgen (
        .cpu_clk(cpu_clk), .cpu_rst(cpu_rst), .hold(hold), .app_pause(app_pause),
        .intv_clk(intv_clk), .locked(intv_locked)
    );

    wire ioctl_download, ioctl_wr, rom_we;
    wire [7:0] ioctl_index, ioctl_dout, rom_wdata;
    wire [24:0] ioctl_addr;
    wire [15:0] rom_waddr;
    intv_stream stream (
        .cpu_clk(cpu_clk), .cpu_rst(cpu_rst),
        .we(stream_we), .waddr(stream_addr), .windex(stream_index),
        .wdown(stream_down), .wdata(stream_data),
        .full(stream_full), .empty(stream_empty),
        .down_level(stream_down), .intv_clk(intv_clk),
        .ioctl_download(ioctl_download), .ioctl_wr(ioctl_wr),
        .ioctl_index(ioctl_index), .ioctl_addr(ioctl_addr), .ioctl_dout(ioctl_dout),
        .rom_we(rom_we), .rom_waddr(rom_waddr), .rom_wdata(rom_wdata)
    );
    wire [31:0] joy_0, joy_1;
    wire [11:0] keypad;
    intv_pad pad (
        .clk(intv_clk),
        .joy1(c64_joy1), .joy2(c64_joy2), .keys(c64_keys), .swap(swap),
        .joy_0(joy_0), .joy_1(joy_1), .keypad(keypad)
    );

    (* ASYNC_REG = "TRUE" *) reg [1:0] hold_r = 2'b11, corerst_r = 2'b11;
    (* ASYNC_REG = "TRUE" *) reg [1:0] ecs_s = 2'b00, voice_s = 2'b11, swap_s = 2'b00;
    (* ASYNC_REG = "TRUE" *) reg [3:0] map_s1 = 4'd0, map_s2 = 4'd0;
    (* ASYNC_REG = "TRUE" *) reg [1:0] fmt_s1 = 2'd0, fmt_s2 = 2'd0;
    always @(posedge intv_clk) begin
        hold_r    <= {hold_r[0], hold};
        corerst_r <= {corerst_r[0], core_reset_req};
        ecs_s     <= {ecs_s[0], ecs};
        voice_s   <= {voice_s[0], voice};
        swap_s    <= {swap_s[0], swap};
        map_s1    <= map_code;
        map_s2    <= map_s1;
        fmt_s1    <= format;
        fmt_s2    <= fmt_s1;
    end

    wire [7:0] vid_r, vid_g, vid_b;
    wire vid_hs, vid_vs, vid_de, vid_ce, vid_hb, vid_vb;
    wire [15:0] aud_l, aud_r;
    wire [15:0] cart_addr, cart_din, cart_dout, rom_ar, rom_in;
    wire [1:0] cart_dm;
    wire cart_stb, rom_stb;
    intv_core machine (
        .clksys(intv_clk), .pll_locked(intv_locked), .pal(1'b0),
        .swap(swap_s[1]), .ecs(ecs_s[1]), .ivoice(voice_s[1]),
        .mapp(map_s2), .format(fmt_s2),
        .reset(hold_r[1] | corerst_r[1] | ~intv_locked),
        .vga_clk(), .vga_ce(vid_ce),
        .vga_r(vid_r), .vga_g(vid_g), .vga_b(vid_b),
        .vga_hs(vid_hs), .vga_vs(vid_vs), .vga_de(vid_de),
        .vga_hb(vid_hb), .vga_vb(vid_vb),
        .joystick_0(joy_0), .joystick_1(joy_1),
        .joystick_analog_0(16'd0), .joystick_analog_1(16'd0),
        .ioctl_download(ioctl_download), .ioctl_index(ioctl_index),
        .ioctl_wr(ioctl_wr), .ioctl_addr(ioctl_addr), .ioctl_dout(ioctl_dout),
        .ioctl_wait(), .ps2_key(11'd0), .keypad(keypad),
        .cart_addr(cart_addr), .cart_stb(cart_stb), .cart_in(cart_dout),
        .cart_out(cart_din), .cart_dm(cart_dm),
        .rom_addr(rom_ar), .rom_stb(rom_stb), .rom_in(rom_in),
        .audio_l(aud_l), .audio_r(aud_r)
    );

    intv_mem mem (
        .clk(intv_clk),
        .rom_we(rom_we), .rom_waddr(rom_waddr), .rom_wdata(rom_wdata),
        .rom_ar(rom_ar), .rom_in(rom_in),
        .cart_addr(cart_addr), .cart_din(cart_din), .cart_dm(cart_dm),
        .cart_in(cart_dout)
    );

    wire [15:0] rgb565 = {vid_r[7:3], vid_g[7:2], vid_b[7:3]};
    intv_pixw pixw (
        .sys_clk(intv_clk), .sys_rst(~intv_locked), .dotst(vid_ce),
        .rgb565(rgb565), .hblank(vid_hb), .vblank(vid_vb),
        .quiet(), .frame_tgl(), .latest(fb_latest), .seq(fb_seq),
        .overruns(fb_over), .frame_lines(fb_lines), .lines_out(), .e_acc(), .ui_dbg(),
        .fb_base(fb_base), .fb_stride(fb_stride),
        .ui_clk(ui_clk), .ui_rst(ui_rst),
        .e_addr(e_addr), .e_cmd(e_cmd), .e_en(e_en), .e_rdy(e_rdy),
        .e_wdf_data(e_wdf_data), .e_wdf_mask(e_wdf_mask), .e_wdf_wren(e_wdf_wren)
    );

    intv_audio audio (
        .intv_clk(intv_clk), .sample(aud_l),
        .mclk(mclk), .sample_en(audio_sample_en),
        .audio_l(audio_l), .audio_r(audio_r)
    );

    // the drive and GCR windows: nothing behind them, they answer at once with 0
    reg drv_ack_r = 1'b0, gcr_ack_r = 1'b0;
    always @(posedge cpu_clk) begin
        drv_ack_r <= drv_io_rd | drv_io_wr;
        gcr_ack_r <= gcr_io_rd | gcr_io_wr;
    end
    assign drv_io_ack = drv_ack_r;
    assign gcr_io_ack = gcr_ack_r;
    assign drv_io_rdata = 8'd0;
    assign gcr_io_rdata = 8'd0;
    assign drv_io_nc = 1'b0;
    assign gcr_io_nc = 1'b0;

    // the raster the host's scaler locks to. 504 dots of 4 sys_clk, 312 lines, colour 0.
    reg [1:0] dph = 2'd0;
    reg [8:0] dx = 9'd0, dy = 9'd0;
    always @(posedge sys_clk) begin
        dph <= dph + 2'd1;
        if (dph == 2'd3) begin
            if (dx == 9'd503) begin
                dx <= 9'd0;
                dy <= (dy == 9'd311) ? 9'd0 : dy + 9'd1;
            end else dx <= dx + 9'd1;
        end
    end
    assign pix_color = 4'd0;
    assign pix_x = {1'b0, dx};
    assign pix_y = dy;

    intv_clk_load ld_mclk (.clk(mclk));
    intv_clk_load ld_gclk (.clk(c64_gclk));
    intv_clk_load ld_sid2 (.clk(sid2x_clk));
    intv_clk_load ld_adc  (.clk(adc_bclk));

    assign IEC_ATN_O = 1'b0;
    assign IEC_CLOCK_O = 1'b0;
    assign IEC_DATA_O = 1'b0;
    assign c64_atn_o = 1'b1;
    assign c64_clk_o = 1'b1;
    assign c64_data_o = 1'b1;
    assign drv_clk_o = 1'b1;
    assign drv_data_o = 1'b1;
    assign SLOT_ADDRDIR = 1'b1;
    assign SLOT_ADDROEn = 1'b1;
    assign SLOT_BA = 1'b1;
    assign SLOT_DATADIR = 1'b1;
    assign SLOT_DATAOEn = 1'b1;
    assign SLOT_DOTCLK = 1'b0;
    assign SLOT_IO1n = 1'b1;
    assign SLOT_IO2n = 1'b1;
    assign SLOT_PHI2 = 1'b0;
    assign SLOT_ROMHn = 1'b1;
    assign SLOT_ROMLn = 1'b1;
    assign slot_a = {16{1'b1}};
    assign slot_ahi_t = 1'b1;
    assign slot_d_o = {8{1'b1}};
    assign slot_d_t = 1'b1;
    assign slot_rst_o = 1'b0;
    assign slot_rw = 1'b1;
    assign ap_addr = 16'd0;
    assign ap_req = 1'b0;
    assign ap_wdata = 8'd0;
    assign c64_ce = 1'b1;
    assign c64_halted = hold | app_pause;
    assign c64_leds = 5'd0;
    assign c_addr = 27'd0;
    assign c_cmd = 3'd0;
    assign c_en = 1'b0;
    assign c_wdf_data = 128'd0;
    assign c_wdf_mask = 16'd0;
    assign c_wdf_wren = 1'b0;
    assign cart_active = 1'b0;
    assign cram_rdata = 4'd0;
    assign d7ff_data = 8'd0;
    assign d7ff_ev = 1'b0;
    assign dbg_ev = 1'b0;
    assign dbg_own = 1'b0;
    assign dbg_stop = 1'b0;
    assign dma_done_tgl = 1'b0;
    assign dma_rdata_q = 8'd0;
    assign drive_dbg = 256'd0;
    assign drive_leds_n = 3'b111;
    assign drv_addr = 26'd0;
    assign drv_be = 4'd0;
    assign drv_tgl = 1'b0;
    assign drv_we = 1'b0;
    assign drv_wdata = 32'd0;
    assign gate_frz = 1'b0;
    assign paddle_adj_en = 1'b0;
    assign paddle_adj_o = 1'b0;
    assign paddle_dis_en = 1'b0;
    assign paddle_dis_o = 1'b0;
    assign pp_data = 8'd0;
    assign pp_eof = 1'b0;
    assign pp_req = 1'b0;
    assign pp_valid = 1'b0;
    assign ram_rdata = 8'd0;
    assign reu_cmd_addr = 24'd0;
    assign reu_cmd_valid = 1'b0;
    assign reu_cmd_we = 1'b0;
    assign reu_wdata = 16'd0;
    assign reu_wdata_we = 2'd0;
    assign sid_lv_data = 8'd0;
    assign sid_sock1_n = 1'b1;
    assign sid_sock2_n = 1'b1;
    assign sid_sock_addr = 1'b0;
    assign smp_f_addr = 27'd0;
    assign smp_f_tgl = 1'b0;
    assign c2n_motor_en = 1'b0;
    assign c2n_motor_o = 1'b0;
    assign c2n_read_en = 1'b0;
    assign c2n_read_o = 1'b0;
    assign c2n_sense_o = 1'b0;
    assign c2n_write_en = 1'b0;
    assign c2n_write_o = 1'b0;
    assign trx_j_rdata = 32'd0;
    assign trx_j_rvalid = 1'b1;
    assign tx_view = 16'd0;
    assign win_cram_addr = 10'd0;
    assign win_cram_use = 1'b0;
    assign win_port_addr = 16'd0;
    assign win_port_rom = 1'b0;
    assign win_port_use = 1'b0;
    assign win_port_wdata = 8'd0;
    assign win_port_we = 1'b0;

endmodule

// A flop that toggles on its clock and that nothing reads: the register load a clock port needs.
module intv_clk_load (input wire clk);
    (* DONT_TOUCH = "TRUE" *) reg t = 1'b0;
    always @(posedge clk) t <= ~t;
endmodule
