`timescale 1ns/1ps
module mem_wb #(
    parameter WIDTH = 32
) (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               mem_wb_flush,
    input  wire               mem_regwrite,
    input  wire [4:0]         mem_rd,
    input  wire [WIDTH-1:0]   mem_alu_result,
    input  wire               mem_memread,
    input  wire [WIDTH-1:0]   mem_mem_rdata,
    output reg              wb_regwrite,
    output reg [4:0]        wb_rd,
    output reg [WIDTH-1:0]  wb_alu_result,
    output reg [WIDTH-1:0]  wb_wb_data
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n || mem_wb_flush) begin
            wb_regwrite   <= 0;
            wb_rd         <= 0;
            wb_alu_result <= 0;
            wb_wb_data    <= 0;
        end else begin
            wb_regwrite   <= mem_regwrite;
            wb_rd         <= mem_rd;
            wb_alu_result <= mem_alu_result;
            wb_wb_data    <= mem_memread ? mem_mem_rdata : mem_alu_result;
        end
    end
endmodule