`timescale 1ns/1ps

module riscv_pipeline (
    input  wire               clk,
    input  wire               rst_n,
    // Instruction memory interface
    output wire [31:0]        imem_addr,
    input  wire [31:0]        imem_rdata,
    // Data memory interface (external)
    output wire [31:0]        dmem_addr,
    output wire               dmem_we,
    output wire [31:0]        dmem_wdata,
    input  wire [31:0]        dmem_rdata,
    input  wire               mem_stall
);

    //=====================================================================
    //  Wires and Signal Declarations
    //=====================================================================
    // IF Signals
    reg  [31:0] pc;
    wire [31:0] pc_plus4 = pc + 32'd4;
    wire [31:0] pc_next;

    // IF/ID Signals
    wire        if_id_write, if_id_flush;
    wire [31:0] id_pc, id_instr;

    // ID Stage Signals
    wire        id_regwrite, id_memread, id_memwrite;
    wire [4:0]  id_rs1, id_rs2, id_rd;
    wire [31:0] id_imm;
    wire        id_branch;
    wire        id_use_imm;
    wire [2:0]  id_alu_ctrl;
    wire [31:0] id_rs1_data, id_rs2_data;

    // ID/EX Signals
    wire        id_ex_flush;
    wire        ex_regwrite, ex_memread, ex_memwrite;
    wire [4:0]  ex_rs1, ex_rs2, ex_rd;
    wire [31:0] ex_imm, ex_rs1_data, ex_rs2_data;
    wire        ex_branch;
    wire        ex_use_imm;
    wire [2:0]  ex_alu_ctrl;
    wire [31:0] ex_pc;

    // EX Stage Signals
    wire [31:0] alu_result;
    wire        zero_flag;
    wire        ex_branch_taken;
    wire [31:0] ex_branch_target;
    wire [31:0] ex_rs1_fwd, ex_rs2_fwd;
    wire [31:0] alu_operand_a, alu_operand_b;

    // EX/MEM Signals
    wire        ex_mem_flush;
    wire        mem_regwrite, mem_memread, mem_memwrite;
    wire [4:0]  mem_rd;
    wire [31:0] mem_alu_result;
    wire [31:0] mem_store_data;
    wire [31:0] mem_mem_rdata;

    // MEM/WB Signals
    wire        wb_regwrite;
    wire [4:0]  wb_rd;
    wire [31:0] wb_alu_result, wb_wb_data;

    // Cache Hierarchy Signals
    wire        l1_req_valid, l1_req_we, l1_resp_valid, l1_stall;
    wire [31:0] l1_req_addr, l1_req_wdata, l1_resp_rdata;

    wire        l2_req_valid, l2_req_we, l2_resp_valid;
    wire [31:0] l2_req_addr, l2_req_wdata, l2_resp_rdata;

    wire        mem_cmd_valid, mem_cmd_we, mem_rsp_valid;
    wire [31:0] mem_cmd_addr, mem_cmd_wdata, mem_rsp_rdata;

    // Hazard Detection Signals
    wire        pc_write_en, if_id_write_en, if_id_flush_en, id_ex_flush_en, pc_src_sel;

    //=====================================================================
    //  IF Stage (Program Counter)
    //=====================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)           pc <= 32'h0;
        else if (pc_write_en) pc <= pc_next;
    end
    assign pc_next   = pc_src_sel ? ex_branch_target : pc_plus4;
    assign imem_addr = pc;

    //=====================================================================
    //  IF/ID Register
    //=====================================================================
    assign if_id_write = if_id_write_en;
    assign if_id_flush = if_id_flush_en;

    if_id if_id_inst (
        .clk(clk),
        .rst_n(rst_n),
        .write_enable(if_id_write),
        .flush(if_id_flush),
        .if_pc(pc),
        .if_instr(imem_rdata),
        .id_pc(id_pc),
        .id_instr(id_instr)
    );

    //=====================================================================
    //  ID Stage (Instruction Decode & Register File Read)
    //=====================================================================
    assign id_rs1      = id_instr[19:15];
    assign id_rs2      = id_instr[24:20];
    assign id_rd       = id_instr[11:7];
    assign id_imm      = id_branch
                         ? {{19{id_instr[31]}}, id_instr[31], id_instr[7],
                            id_instr[30:25], id_instr[11:8], 1'b0}  // B-type
                         : {{20{id_instr[31]}}, id_instr[31:20]};    // I-type
    assign id_branch   = (id_instr[6:0] == 7'b1100011);         // B-type
    assign id_memread  = (id_instr[6:0] == 7'b0000011);         // Load
    assign id_memwrite = (id_instr[6:0] == 7'b0100011);         // Store
    assign id_regwrite = !(id_memwrite || id_branch);
    assign id_use_imm  = (id_instr[6:0] == 7'b0010011);         // ADDI, ANDI, ORI

    assign id_alu_ctrl =
        (id_instr[6:0] == 7'b0110011) ? (
            (id_instr[14:12] == 3'b000 && id_instr[31:25] == 7'b0100000) ? 3'b001 : // SUB
            (id_instr[14:12] == 3'b000) ? 3'b000 : // ADD
            (id_instr[14:12] == 3'b111) ? 3'b010 : // AND
            (id_instr[14:12] == 3'b110) ? 3'b011 : // OR
            3'b000
        ) :
        (id_instr[6:0] == 7'b0010011) ? (
            (id_instr[14:12] == 3'b111) ? 3'b010 : // ANDI
            (id_instr[14:12] == 3'b110) ? 3'b011 : // ORI
            3'b000                                 // ADDI
        ) : 3'b000;

    regfile rf (
        .clk(clk),
        .rst_n(rst_n),
        .we(wb_regwrite),
        .ra1(id_rs1),
        .ra2(id_rs2),
        .wa(wb_rd),
        .wd(wb_wb_data),
        .rd1(id_rs1_data),
        .rd2(id_rs2_data)
    );

    //=====================================================================
    //  ID/EX Register
    //=====================================================================
    assign id_ex_flush = id_ex_flush_en;

    id_ex id_ex_inst (
        .clk(clk),
        .rst_n(rst_n),
        .write_enable(1'b1),
        .flush(id_ex_flush),
        .reg_write_in(id_regwrite),
        .mem_read_in(id_memread),
        .mem_write_in(id_memwrite),
        .rs1_in(id_rs1),
        .rs2_in(id_rs2),
        .rd_in(id_rd),
        .imm_in(id_imm),
        .rs1_data_in(id_rs1_data),
        .rs2_data_in(id_rs2_data),
        .branch_in(id_branch),
        .use_imm_in(id_use_imm),
        .alu_ctrl_in(id_alu_ctrl),
        .pc_in(id_pc),
        .reg_write_out(ex_regwrite),
        .mem_read_out(ex_memread),
        .mem_write_out(ex_memwrite),
        .rs1_out(ex_rs1),
        .rs2_out(ex_rs2),
        .rd_out(ex_rd),
        .imm_out(ex_imm),
        .rs1_data_out(ex_rs1_data),
        .rs2_data_out(ex_rs2_data),
        .branch_out(ex_branch),
        .use_imm_out(ex_use_imm),
        .alu_ctrl_out(ex_alu_ctrl),
        .pc_out(ex_pc)
    );

    //=====================================================================
    //  EX Stage (Forwarding, ALU Execution, Branch Calculation)
    //=====================================================================
    assign ex_rs1_fwd =
        (ex_rs1 != 5'd0 && mem_regwrite && (mem_rd == ex_rs1)) ? mem_alu_result :
        (ex_rs1 != 5'd0 && wb_regwrite  && (wb_rd  == ex_rs1)) ? wb_wb_data :
        ex_rs1_data;

    assign ex_rs2_fwd =
        (ex_rs2 != 5'd0 && mem_regwrite && (mem_rd == ex_rs2)) ? mem_alu_result :
        (ex_rs2 != 5'd0 && wb_regwrite  && (wb_rd  == ex_rs2)) ? wb_wb_data :
        ex_rs2_data;

    assign alu_operand_a = ex_rs1_fwd;
    assign alu_operand_b = ex_use_imm ? ex_imm : ex_rs2_fwd;

    alu alu_inst (
        .a(alu_operand_a),
        .b(alu_operand_b),
        .alucntl(ex_alu_ctrl),
        .result(alu_result),
        .zero(zero_flag)
    );

    assign ex_branch_target = ex_pc + ex_imm; // B-type imm already has bit[0]=0
    assign ex_branch_taken  = ex_branch & zero_flag;

    //=====================================================================
    //  EX/MEM Register
    //=====================================================================
    assign ex_mem_flush = 1'b0;

    ex_mem ex_mem_inst (
        .clk(clk),
        .rst_n(rst_n),
        .ex_mem_flush(ex_mem_flush),
        .ex_regwrite(ex_regwrite),
        .ex_memread(ex_memread),
        .ex_memwrite(ex_memwrite),
        .ex_rd(ex_rd),
        .ex_alu_result(alu_result),
        .ex_rs2_data(ex_rs2_fwd),
        .mem_regwrite(mem_regwrite),
        .mem_memread(mem_memread),
        .mem_memwrite(mem_memwrite),
        .mem_rd(mem_rd),
        .mem_alu_result(mem_alu_result),
        .mem_store_data(mem_store_data)
    );

    //=====================================================================
    //  MEM Stage -> Cache Hierarchy
    //=====================================================================
    assign l1_req_valid = mem_memread || mem_memwrite;
    assign l1_req_addr  = mem_alu_result;
    assign l1_req_we    = mem_memwrite;
    assign l1_req_wdata = mem_store_data;

    assign mem_mem_rdata = l1_resp_rdata;

    cache_l1 l1_cache (
        .clk(clk),
        .rst_n(rst_n),
        .proc_req_valid(l1_req_valid),
        .proc_req_addr(l1_req_addr),
        .proc_req_we(l1_req_we),
        .proc_req_wdata(l1_req_wdata),
        .proc_resp_rdata(l1_resp_rdata),
        .proc_resp_valid(l1_resp_valid),
        .proc_stall(l1_stall),
        .lower_req_valid(l2_req_valid),
        .lower_req_addr(l2_req_addr),
        .lower_req_we(l2_req_we),
        .lower_req_wdata(l2_req_wdata),
        .lower_rsp_valid(l2_resp_valid),
        .lower_rsp_rdata(l2_resp_rdata)
    );

    cache_l2 l2_cache (
        .clk(clk),
        .rst_n(rst_n),
        .mem_req_valid(l2_req_valid),
        .mem_req_addr(l2_req_addr),
        .mem_req_we(l2_req_we),
        .mem_req_wdata(l2_req_wdata),
        .mem_resp_rdata(l2_resp_rdata),
        .mem_resp_valid(l2_resp_valid),
        .mem_stall(/* unused */),
        .mem_cmd_valid(mem_cmd_valid),
        .mem_cmd_addr(mem_cmd_addr),
        .mem_cmd_we(mem_cmd_we),
        .mem_cmd_wdata(mem_cmd_wdata),
        .mem_rsp_valid(mem_rsp_valid),
        .mem_rsp_rdata(mem_rsp_rdata)
    );

    memory main_memory (
        .clk(clk),
        .rst_n(rst_n),
        .rd_en(~mem_cmd_we && mem_cmd_valid),
        .wr_en(mem_cmd_we && mem_cmd_valid),
        .rd_addr(mem_cmd_addr[13:2]),
        .wr_addr(mem_cmd_addr[13:2]),
        .wr_data(mem_cmd_wdata),
        .rd_data(mem_rsp_rdata),
        .rd_valid(mem_rsp_valid)
    );

    //=====================================================================
    //  MEM/WB Register
    //=====================================================================
    mem_wb mem_wb_inst (
        .clk(clk),
        .rst_n(rst_n),
        .mem_wb_flush(1'b0),
        .mem_regwrite(mem_regwrite),
        .mem_rd(mem_rd),
        .mem_alu_result(mem_alu_result),
        .mem_memread(mem_memread),
        .mem_mem_rdata(mem_mem_rdata),
        .wb_regwrite(wb_regwrite),
        .wb_rd(wb_rd),
        .wb_alu_result(wb_alu_result),
        .wb_wb_data(wb_wb_data)
    );

    //=====================================================================
    //  Hazard Detection Unit
    //=====================================================================
    HazardDetect hazard_detect_inst (
        .clk(clk),
        .rst_n(rst_n),
        .ex_memread(ex_memread),
        .ex_rd(ex_rd),
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .ex_branch(ex_branch),
        .ex_branch_taken(ex_branch_taken),
        .ex_branch_target(ex_branch_target),
        .mem_stall(l1_stall),
        .pc_write(pc_write_en),
        .if_id_write(if_id_write_en),
        .if_id_flush(if_id_flush_en),
        .id_ex_flush(id_ex_flush_en),
        .pc_src(pc_src_sel)
    );

    //=====================================================================
    //  Unused outputs
    //=====================================================================
    assign dmem_addr  = 32'd0;
    assign dmem_we    = 1'b0;
    assign dmem_wdata = 32'd0;

endmodule