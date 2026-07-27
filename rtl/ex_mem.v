`timescale 1ns/1ps
module ex_mem #(
    parameter WIDTH = 32
) (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               ex_mem_flush,
    input  wire               ex_regwrite,
    input  wire               ex_memread,
    input  wire               ex_memwrite,
    input  wire [4:0]         ex_rd,
    input  wire [WIDTH-1:0]   ex_alu_result,
    input  wire [WIDTH-1:0]   ex_rs2_data,
    output reg                mem_regwrite,
    output reg                mem_memread,
    output reg                mem_memwrite,
    output reg  [4:0]         mem_rd,
    output reg  [WIDTH-1:0]   mem_alu_result,
    output reg  [WIDTH-1:0]   mem_store_data
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n || ex_mem_flush) begin
            mem_regwrite    <= 0;
            mem_memread     <= 0;
            mem_memwrite    <= 0;
            mem_rd          <= 5'd0;
            mem_alu_result  <= 0;
            mem_store_data  <= 0;
        end else begin
            mem_regwrite    <= ex_regwrite;
            mem_memread     <= ex_memread;
            mem_memwrite    <= ex_memwrite;
            mem_rd          <= ex_rd;
            mem_alu_result  <= ex_alu_result;
            mem_store_data  <= ex_rs2_data;
        end
    end
endmodule