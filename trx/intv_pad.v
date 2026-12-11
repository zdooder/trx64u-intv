// Hand controllers from the host joystick and the C64 key matrix. Joystick bits
// are active high: 0 up, 1 down, 2 left, 3 right, 4 fire. Matrix index is
// row * 8 + col, active high. The disc nibble the machine decodes is
// {North, South, West, East}, so bit 0 is East. Fire is Action Up. Left Shift
// is the left action, Right Shift is the right action. Control is the menu
// modifier, not a game button. Keypad
// is the number keys, Space is Clear, Return is Enter. Written for this port.
// GPL-3.0-or-later.
`timescale 1ns / 1ps
module intv_pad (
    input  wire        clk,
    input  wire [4:0]  joy1,
    input  wire [4:0]  joy2,
    input  wire [63:0] keys,
    input  wire        swap,
    output wire [31:0] joy_0,
    output wire [31:0] joy_1,
    output wire [11:0] keypad
);
    // joy and keys are sys_clk / cpu_clk; swap is cpu_clk. Sample them here.
    (* ASYNC_REG = "TRUE" *) reg [4:0]  joy1_s1 = 5'd0, joy1_s2 = 5'd0;
    (* ASYNC_REG = "TRUE" *) reg [4:0]  joy2_s1 = 5'd0, joy2_s2 = 5'd0;
    (* ASYNC_REG = "TRUE" *) reg [63:0] keys_s1 = 64'd0, keys_s2 = 64'd0;
    (* ASYNC_REG = "TRUE" *) reg [1:0]  swap_s = 2'b00;
    always @(posedge clk) begin
        joy1_s1 <= joy1;
        joy1_s2 <= joy1_s1;
        joy2_s1 <= joy2;
        joy2_s2 <= joy2_s1;
        keys_s1 <= keys;
        keys_s2 <= keys_s1;
        swap_s  <= {swap_s[0], swap};
    end
    // C64 matrix, row * 8 + col.
    localparam K_RET = 6'd1;
    localparam K_W   = 6'd9;
    localparam K_A   = 6'd10;
    localparam K_4   = 6'd11;
    localparam K_S   = 6'd13;
    localparam K_5   = 6'd16;
    localparam K_D   = 6'd18;
    localparam K_6   = 6'd19;
    localparam K_7   = 6'd24;
    localparam K_8   = 6'd27;
    localparam K_9   = 6'd32;
    localparam K_0   = 6'd35;
    localparam K_1   = 6'd56;
    localparam K_2   = 6'd59;
    localparam K_3   = 6'd8;
    localparam K_SPC = 6'd60;
    localparam K_LSH = 6'd15;  // row 1, col 7
    localparam K_RSH = 6'd52;  // row 6, col 4

    wire up    = joy1_s2[0] | keys_s2[K_W];
    wire down  = joy1_s2[1] | keys_s2[K_S];
    wire left  = joy1_s2[2] | keys_s2[K_A];
    wire right = joy1_s2[3] | keys_s2[K_D];
    wire fire  = joy1_s2[4];
    wire [3:0] disc = {up, down, left, right};

    wire up2    = joy2_s2[0];
    wire down2  = joy2_s2[1];
    wire left2  = joy2_s2[2];
    wire right2 = joy2_s2[3];
    wire fire2  = joy2_s2[4];
    wire [3:0] disc2 = {up2, down2, left2, right2};

    // bit 4 Action Up, bit 5 left action, bit 6 right action,
    // bit 7 Clear, bit 8 Enter, bits 9..18 digits 0..9
    wire [31:0] word1 = {13'd0, keys_s2[K_9], keys_s2[K_8], keys_s2[K_7], keys_s2[K_6], keys_s2[K_5],
                         keys_s2[K_4], keys_s2[K_3], keys_s2[K_2], keys_s2[K_1], keys_s2[K_0],
                         keys_s2[K_RET], keys_s2[K_SPC], keys_s2[K_RSH], keys_s2[K_LSH], fire, disc};
    wire [31:0] word2 = {27'd0, fire2, disc2};

    assign joy_0 = swap_s[1] ? word2 : word1;
    assign joy_1 = swap_s[1] ? word1 : word2;
    // keypad: 11 Clear, 10 Enter, 9..0 the digits.
    assign keypad = {keys_s2[K_SPC], keys_s2[K_RET], keys_s2[K_9], keys_s2[K_8], keys_s2[K_7], keys_s2[K_6],
                     keys_s2[K_5], keys_s2[K_4], keys_s2[K_3], keys_s2[K_2], keys_s2[K_1], keys_s2[K_0]};
endmodule
