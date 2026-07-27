`timescale 1ns/1ps
module alu #(
    parameter WIDTH = 32
) (
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    input  wire [2:0]       alucntl,
    output wire [WIDTH-1:0] result,
    output wire             zero
);

    // ALU operations
    wire [WIDTH-1:0] add_result = a + b;
    wire [WIDTH-1:0] sub_result = a - b;
    wire [WIDTH-1:0] and_result = a & b;
    wire [WIDTH-1:0] or_result  = a | b;

    assign result = (alucntl == 3'b000) ? add_result :
                    (alucntl == 3'b001) ? sub_result :
                    (alucntl == 3'b010) ? and_result :
                    (alucntl == 3'b011) ? or_result :
                    {WIDTH{1'b0}};

    // Zero flag: set when result is zero
    assign zero   = (result == {WIDTH{1'b0}});

endmodule
