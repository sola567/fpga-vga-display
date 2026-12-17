// Simple VGA Pattern Generator
//
// Description: Single-file VGA controller displaying test patterns
// Author:      Clarence Blay
// Date:        November 2025
// Target:      Digilent Basys 3 (Xilinx Artix-7 XC7A35T)
//
// Features:
//   - VGA 640x480 @ 60 Hz output
//   - 4 selectable test patterns (SW1:SW0)
//   - 12-bit colour, no framebuffer (patterns generated directly)
//   - Pixel clock from a Clocking Wizard PLL (clk_wiz_0)

module SIMPLE_VGA (
    input  logic       clk,          // 100 MHz system clock
    input  logic       rst,          // Reset button (BTNC)
    input  logic [1:0] sw,           // Switches for pattern selection
    output logic       vga_hsync,    // VGA horizontal sync (active low)
    output logic       vga_vsync,    // VGA vertical sync (active low)
    output logic [3:0] vga_r,        // VGA red (4 bits)
    output logic [3:0] vga_g,        // VGA green (4 bits)
    output logic [3:0] vga_b         // VGA blue (4 bits)
);

    //==========================================================================
    // Pixel Clock: 100 MHz -> ~25.175 MHz (Clocking Wizard PLL)
    //==========================================================================
    logic clk_pix;
    logic pll_locked;

    clk_wiz_0 vga_pll_inst (
        .clk_in1  (clk),
        .reset    (rst),
        .clk_out1 (clk_pix),
        .locked   (pll_locked)
    );

    // Hold the VGA logic in reset until the PLL output is stable
    logic rst_pix;
    assign rst_pix = rst | ~pll_locked;

    //==========================================================================
    // VGA Timing Parameters (640x480 @ 60 Hz)
    //==========================================================================
    // Horizontal timing (pixels)
    localparam H_DISPLAY = 640;   // Display area
    localparam H_FRONT   = 16;    // Front porch
    localparam H_SYNC    = 96;    // Sync pulse
    localparam H_BACK    = 48;    // Back porch
    localparam H_TOTAL   = 800;   // Total pixels

    // Vertical timing (lines)
    localparam V_DISPLAY = 480;   // Display area
    localparam V_FRONT   = 10;    // Front porch
    localparam V_SYNC    = 2;     // Sync pulse
    localparam V_BACK    = 33;    // Back porch
    localparam V_TOTAL   = 525;   // Total lines

    //==========================================================================
    // VGA Timing Counters
    //==========================================================================
    logic [9:0] h_count;  // Horizontal counter (0-799)
    logic [9:0] v_count;  // Vertical counter (0-524)

    // Horizontal counter
    always_ff @(posedge clk_pix or posedge rst_pix) begin
        if (rst_pix)
            h_count <= 0;
        else if (h_count == H_TOTAL - 1)
            h_count <= 0;
        else
            h_count <= h_count + 1;
    end

    // Vertical counter (increments when the horizontal counter wraps)
    always_ff @(posedge clk_pix or posedge rst_pix) begin
        if (rst_pix)
            v_count <= 0;
        else if (h_count == H_TOTAL - 1) begin
            if (v_count == V_TOTAL - 1)
                v_count <= 0;
            else
                v_count <= v_count + 1;
        end
    end

    //==========================================================================
    // Sync Signal Generation (registered, aligned with the RGB outputs)
    //==========================================================================
    always_ff @(posedge clk_pix or posedge rst_pix) begin
        if (rst_pix) begin
            vga_hsync <= 1'b1;
            vga_vsync <= 1'b1;
        end else begin
            // Hsync: low during sync pulse (656-751)
            vga_hsync <= ~((h_count >= H_DISPLAY + H_FRONT) &&
                           (h_count <  H_DISPLAY + H_FRONT + H_SYNC));
            // Vsync: low during sync pulse (490-491)
            vga_vsync <= ~((v_count >= V_DISPLAY + V_FRONT) &&
                           (v_count <  V_DISPLAY + V_FRONT + V_SYNC));
        end
    end

    //==========================================================================
    // Video Active Region Detection
    //==========================================================================
    logic video_on;
    assign video_on = (h_count < H_DISPLAY) && (v_count < V_DISPLAY);

    //==========================================================================
    // Circle Geometry (combinational, so it uses the current pixel)
    //==========================================================================
    localparam int CX = 320;   // Circle centre x
    localparam int CY = 240;   // Circle centre y
    localparam int R  = 200;   // Circle radius

    logic signed [11:0] dx, dy;
    assign dx = $signed({2'b00, h_count}) - CX;
    assign dy = $signed({2'b00, v_count}) - CY;

    logic in_circle;
    assign in_circle = (dx * dx + dy * dy) <= (R * R);

    //==========================================================================
    // Pattern Generation
    //==========================================================================
    always_ff @(posedge clk_pix or posedge rst_pix) begin
        if (rst_pix) begin
            vga_r <= 4'h0;
            vga_g <= 4'h0;
            vga_b <= 4'h0;
        end else if (video_on) begin
            case (sw)
                2'b00: begin  // Pattern 0: Colour bars, 80 pixels wide
                    if (h_count < 80) begin          // White
                        vga_r <= 4'hF; vga_g <= 4'hF; vga_b <= 4'hF;
                    end else if (h_count < 160) begin // Yellow
                        vga_r <= 4'hF; vga_g <= 4'hF; vga_b <= 4'h0;
                    end else if (h_count < 240) begin // Cyan
                        vga_r <= 4'h0; vga_g <= 4'hF; vga_b <= 4'hF;
                    end else if (h_count < 320) begin // Green
                        vga_r <= 4'h0; vga_g <= 4'hF; vga_b <= 4'h0;
                    end else if (h_count < 400) begin // Magenta
                        vga_r <= 4'hF; vga_g <= 4'h0; vga_b <= 4'hF;
                    end else if (h_count < 480) begin // Red
                        vga_r <= 4'hF; vga_g <= 4'h0; vga_b <= 4'h0;
                    end else if (h_count < 560) begin // Blue
                        vga_r <= 4'h0; vga_g <= 4'h0; vga_b <= 4'hF;
                    end else begin                    // Black
                        vga_r <= 4'h0; vga_g <= 4'h0; vga_b <= 4'h0;
                    end
                end

                2'b01: begin  // Pattern 1: Checkerboard, 32-pixel squares
                    if (h_count[5] ^ v_count[5]) begin
                        vga_r <= 4'hF; vga_g <= 4'hF; vga_b <= 4'hF;
                    end else begin
                        vga_r <= 4'h0; vga_g <= 4'h0; vga_b <= 4'h0;
                    end
                end

                2'b10: begin  // Pattern 2: RGB gradient
                    vga_r <= h_count[9:6];  // Red increases left to right
                    vga_g <= v_count[9:6];  // Green increases top to bottom
                    vga_b <= 4'h8;          // Blue fixed at mid level
                end

                2'b11: begin  // Pattern 3: White circle on black
                    if (in_circle) begin
                        vga_r <= 4'hF; vga_g <= 4'hF; vga_b <= 4'hF;
                    end else begin
                        vga_r <= 4'h0; vga_g <= 4'h0; vga_b <= 4'h0;
                    end
                end
            endcase
        end else begin
            // Blanking interval: output black
            vga_r <= 4'h0;
            vga_g <= 4'h0;
            vga_b <= 4'h0;
        end
    end

endmodule
