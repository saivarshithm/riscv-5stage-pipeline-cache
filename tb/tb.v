`timescale 1ns/1ps

module tb_riscv_pipeline;

    // Clock and reset
    reg clk;
    reg rst_n;

    // Instruction memory signals
    wire [31:0] imem_addr;
    wire [31:0] imem_rdata;

    // Instantiate the RISC-V pipeline
    riscv_pipeline dut (
        .clk(clk),
        .rst_n(rst_n),
        .imem_addr(imem_addr),
        .imem_rdata(imem_rdata),
        .dmem_addr(),       // unused — cache hierarchy is internal
        .dmem_we(),         // unused
        .dmem_wdata(),      // unused
        .dmem_rdata(32'd0), // grounded — not used
        .mem_stall(1'b0)    // grounded — stall comes from l1_stall internally
    );

    // Simple instruction memory (ROM)
    imem #(
        .ADDR_WIDTH(12),
        .DATA_WIDTH(32),
        .MEM_FILE("imem.hex")
    ) imem_inst (
        .addr(imem_addr[13:2]),
        .rd(imem_rdata)
    );

    // Clock generation (10ns period = 100MHz)
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Reset sequence
    initial begin
        rst_n = 0;
        #12;
        rst_n = 1;
    end

    // Monitor PC and verify arithmetic program execution
    integer cycle_count;
    initial begin
        cycle_count = 0;
        forever @(posedge clk) begin
            if (rst_n) begin
                cycle_count = cycle_count + 1;
                $display("Time=%0t Cycle=%0d PC=%h", $time, cycle_count, dut.pc);
                if (cycle_count > 10) begin
                    $display("DBG ex_rd=%0d ex_regwrite=%0d alu=%0h wb_rd=%0d wb_regwrite=%0d wb_data=%0h",
                             dut.ex_rd, dut.ex_regwrite, dut.alu_result, dut.wb_rd, dut.wb_regwrite, dut.wb_wb_data);
                end
                if (cycle_count == 80) begin
                    if ((dut.rf.rf[1] !== 32'd1) ||
                        (dut.rf.rf[2] !== 32'd2) ||
                        (dut.rf.rf[3] !== 32'd3) ||
                        (dut.rf.rf[4] !== 32'hffffffff) ||
                        (dut.rf.rf[5] !== 32'd2) ||
                        (dut.rf.rf[6] !== 32'd3) ||
                        (dut.rf.rf[7] !== 32'd4)) begin
                        $display("REGISTER CHECK FAILED: x1=%0d x2=%0d x3=%0d x4=%0d x5=%0d x6=%0d x7=%0d",
                                 dut.rf.rf[1], dut.rf.rf[2], dut.rf.rf[3], dut.rf.rf[4], dut.rf.rf[5], dut.rf.rf[6], dut.rf.rf[7]);
                        $fatal(1, "Register file contents did not match the expected arithmetic results");
                    end
                    $display("--------------------------------------------------");
                    $display("      REGISTER CHECK PASSED SUCCESSFULLY!          ");
                    $display("--------------------------------------------------");
                    $finish;
                end
            end
        end
    end

    // Dump waves for GTKWave
    initial begin
        $dumpfile("tb_riscv_pipeline.vcd");
        $dumpvars(0, tb_riscv_pipeline);
    end

endmodule