`timescale 1ns/1ps
module HazardDetect #(
    parameter WIDTH = 32
) (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               ex_memread,
    input  wire [4:0]         ex_rd,
    input  wire [4:0]         id_rs1,
    input  wire [4:0]         id_rs2,
    input  wire               ex_branch,
    input  wire               ex_branch_taken,
    input  wire [WIDTH-1:0]   ex_branch_target,
    input  wire               mem_stall,
    output reg                pc_write,
    output reg                if_id_write,
    output reg                if_id_flush,
    output reg                id_ex_flush,
    output reg                pc_src
);
    always @* begin
        pc_write       = 1'b1;
        if_id_write    = 1'b1;
        if_id_flush    = 1'b0;
        id_ex_flush    = 1'b0;
        pc_src         = 1'b0;

        if (ex_memread && ((ex_rd == id_rs1) || (ex_rd == id_rs2))) begin
            pc_write       = 1'b0;
            if_id_write    = 1'b0;
            id_ex_flush    = 1'b1;
        end
        else if (ex_branch) begin
            pc_write       = 1'b0;
            if_id_write    = 1'b0;
            if (ex_branch_taken) begin
                if_id_flush  = 1'b1;
                pc_src       = 1'b1;
            end else begin
                pc_src       = 1'b0;
            end
        end
        else if (mem_stall) begin
            pc_write       = 1'b0;
            if_id_write    = 1'b0;
            id_ex_flush    = 1'b1;
        end
    end
endmodule