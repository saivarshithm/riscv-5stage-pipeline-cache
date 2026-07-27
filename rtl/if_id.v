`timescale 1ns/1ps
module if_id #(
    parameter WIDTH = 32
) (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               write_enable,
    input  wire               flush,
    input  wire [WIDTH-1:0]   if_pc,
    input  wire [WIDTH-1:0]   if_instr,
    output reg [WIDTH-1:0]    id_pc,
    output reg [WIDTH-1:0]    id_instr
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n || flush) begin
            id_pc    <= 0;
            id_instr <= 0;
        end else if (write_enable) begin
            id_pc    <= if_pc;
            id_instr <= if_instr;
        end
    end
endmodule