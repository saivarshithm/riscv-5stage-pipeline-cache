`timescale 1ns/1ps
module cache_l1 #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32
) (
    input  wire                       clk,
    input  wire                       rst_n,
    input  wire                       proc_req_valid,
    input  wire [ADDR_WIDTH-1:0]       proc_req_addr,
    input  wire                       proc_req_we,
    input  wire [DATA_WIDTH-1:0]       proc_req_wdata,
    output reg  [DATA_WIDTH-1:0]       proc_resp_rdata,
    output reg                        proc_resp_valid,
    output reg                        proc_stall,
    output reg                        lower_req_valid,
    output reg [ADDR_WIDTH-1:0]       lower_req_addr,
    output reg                        lower_req_we,
    output reg [DATA_WIDTH-1:0]       lower_req_wdata,
    input  wire                       lower_rsp_valid,
    input  wire [DATA_WIDTH-1:0]       lower_rsp_rdata
);
    always @* begin
        proc_resp_rdata = proc_req_wdata;
        proc_resp_valid = proc_req_valid;
        proc_stall      = 1'b0;

        lower_req_valid = proc_req_valid;
        lower_req_addr  = proc_req_addr;
        lower_req_we    = proc_req_we;
        lower_req_wdata = proc_req_wdata;
    end
endmodule