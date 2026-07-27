`timescale 1ns/1ps
module cache_l2 #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32
) (
    input  wire                       clk,
    input  wire                       rst_n,
    input  wire                       mem_req_valid,
    input  wire [ADDR_WIDTH-1:0]       mem_req_addr,
    input  wire                       mem_req_we,
    input  wire [DATA_WIDTH-1:0]       mem_req_wdata,
    output reg  [DATA_WIDTH-1:0]       mem_resp_rdata,
    output reg                        mem_resp_valid,
    output reg                        mem_stall,
    output reg                        mem_cmd_valid,
    output reg [ADDR_WIDTH-1:0]       mem_cmd_addr,
    output reg                        mem_cmd_we,
    output reg [DATA_WIDTH-1:0]       mem_cmd_wdata,
    input  wire                       mem_rsp_valid,
    input  wire [DATA_WIDTH-1:0]       mem_rsp_rdata
);
    always @* begin
        mem_resp_rdata = mem_req_wdata;
        mem_resp_valid = mem_req_valid;
        mem_stall      = 1'b0;

        mem_cmd_valid  = mem_req_valid;
        mem_cmd_addr   = mem_req_addr;
        mem_cmd_we     = mem_req_we;
        mem_cmd_wdata  = mem_req_wdata;
    end
endmodule