`timescale 1ns/1ps
module id_ex #(
    parameter WIDTH = 32,
    parameter REGFILE_WIDTH = 5
) (
    input  wire                       clk,
    input  wire                       rst_n,
    input  wire                       write_enable,
    input  wire                       flush,
    input  wire                       reg_write_in,
    input  wire                       mem_read_in,
    input  wire                       mem_write_in,
    input  wire [REGFILE_WIDTH-1:0]   rs1_in,
    input  wire [REGFILE_WIDTH-1:0]   rs2_in,
    input  wire [REGFILE_WIDTH-1:0]   rd_in,
    input  wire [WIDTH-1:0]           imm_in,
    input  wire [WIDTH-1:0]           rs1_data_in,
    input  wire [WIDTH-1:0]           rs2_data_in,
    input  wire                       branch_in,
    input  wire                       use_imm_in,
    input  wire [2:0]                 alu_ctrl_in,
    input  wire [WIDTH-1:0]           pc_in,
    output reg                        reg_write_out,
    output reg                        mem_read_out,
    output reg                        mem_write_out,
    output reg  [REGFILE_WIDTH-1:0]   rs1_out,
    output reg  [REGFILE_WIDTH-1:0]   rs2_out,
    output reg  [REGFILE_WIDTH-1:0]   rd_out,
    output reg  [WIDTH-1:0]           imm_out,
    output reg  [WIDTH-1:0]           rs1_data_out,
    output reg  [WIDTH-1:0]           rs2_data_out,
    output reg                        branch_out,
    output reg                        use_imm_out,
    output reg  [2:0]                 alu_ctrl_out,
    output reg  [WIDTH-1:0]           pc_out
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n || flush) begin
            reg_write_out   <= 0;
            mem_read_out    <= 0;
            mem_write_out   <= 0;
            rs1_out         <= 0;
            rs2_out         <= 0;
            rd_out          <= 0;
            imm_out         <= 0;
            rs1_data_out    <= 0;
            rs2_data_out    <= 0;
            branch_out      <= 0;
            use_imm_out     <= 0;
            alu_ctrl_out    <= 0;
            pc_out          <= 0;
        end else if (write_enable) begin
            reg_write_out   <= reg_write_in;
            mem_read_out    <= mem_read_in;
            mem_write_out   <= mem_write_in;
            rs1_out         <= rs1_in;
            rs2_out         <= rs2_in;
            rd_out          <= rd_in;
            imm_out         <= imm_in;
            rs1_data_out    <= rs1_data_in;
            rs2_data_out    <= rs2_data_in;
            branch_out      <= branch_in;
            use_imm_out     <= use_imm_in;
            alu_ctrl_out    <= alu_ctrl_in;
            pc_out          <= pc_in;
        end
    end
endmodule