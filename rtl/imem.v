`timescale 1ns/1ps

module imem #(
    parameter ADDR_WIDTH = 12,          // 12-bit byte-address width matching tb.v
    parameter DATA_WIDTH = 32,
    parameter MEM_FILE   = "imem.hex"
) (
    input  wire [ADDR_WIDTH-1:0] addr,  // [11:0] byte address
    output wire [DATA_WIDTH-1:0] rd
);

    localparam MEM_DEPTH = 1 << (ADDR_WIDTH - 2); // 1024 words
    reg [DATA_WIDTH-1:0] mem [0:MEM_DEPTH-1];

    integer i, fd, load_count, status;
    reg [2047:0] dynamic_file;
    reg file_loaded;

    // Line-by-line hex loader macro
    `define LOAD_HEX_FILE(FILE_PATH) \
        if (!file_loaded) begin \
            fd = $fopen(FILE_PATH, "r"); \
            if (fd != 0) begin \
                $display("IMEM: Loading hex file from: %0s", FILE_PATH); \
                load_count = 0; \
                while (!$feof(fd) && load_count < MEM_DEPTH) begin \
                    status = $fscanf(fd, "%h\n", mem[load_count]); \
                    if (status == 1) load_count = load_count + 1; \
                end \
                $fclose(fd); \
                $display("IMEM: Successfully loaded %0d instructions.", load_count); \
                file_loaded = 1; \
            end \
        end

    initial begin
        file_loaded = 0;

        // 1. Pre-fill memory array with RISC-V NOPs (addi x0, x0, 0)
        for (i = 0; i < MEM_DEPTH; i = i + 1) begin
            mem[i] = 32'h00000013;
        end

        // 2. Load from CLI command (+HEX_FILE=<path>)
        if ($value$plusargs("HEX_FILE=%s", dynamic_file)) begin
            `LOAD_HEX_FILE(dynamic_file)
        end

        // 3. Search parameter path and common project paths
        `LOAD_HEX_FILE(MEM_FILE)
        `LOAD_HEX_FILE("imem.hex")
        `LOAD_HEX_FILE("tb/imem.hex")
        `LOAD_HEX_FILE("rtl/imem.hex")
        `LOAD_HEX_FILE("../imem.hex")
        `LOAD_HEX_FILE("../tb/imem.hex")
        `LOAD_HEX_FILE("../rtl/imem.hex")

        if (!file_loaded) begin
            $display("WARNING: Could not locate hex file. Memory running with default NOPs.");
        end
    end

    `undef LOAD_HEX_FILE

    // Word-aligned lookup: bits [11:2] select 32-bit word indices 0 to 1023
    assign rd = mem[addr[ADDR_WIDTH-1:2]];

endmodule