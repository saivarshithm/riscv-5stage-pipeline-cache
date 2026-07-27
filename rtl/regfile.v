`timescale 1ns/1ps

module regfile (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        we,   // Write enable
    input  wire [4:0]  ra1,  // Read address 1 (rs1)
    input  wire [4:0]  ra2,  // Read address 2 (rs2)
    input  wire [4:0]  wa,   // Write address (rd)
    input  wire [31:0] wd,   // Write data
    output wire [31:0] rd1,  // Read data 1
    output wire [31:0] rd2   // Read data 2
);

    reg [31:0] rf [0:31];
    integer i;

    // Synchronous write / Reset logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) begin
                rf[i] <= 32'h00000000;
            end
        end else if (we && (wa != 5'd0)) begin
            rf[wa] <= wd;
        end
    end

    // Combinational read (x0 is hardwired to 0)
    assign rd1 = (ra1 == 5'd0) ? 32'h00000000 : rf[ra1];
    assign rd2 = (ra2 == 5'd0) ? 32'h00000000 : rf[ra2];

endmodule