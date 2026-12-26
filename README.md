# RISC-V 5-Stage Pipeline with Two-Level Cache Hierarchy

A fully functional **RV32I** integer pipeline processor in pure **Verilog-2001**. Classic 5-stage in-order pipeline with full hazard handling (load-use, branch, cache-miss stalls + EX/MEM forwarding) and a two-level L1/L2 data cache hierarchy backed by a synchronous SRAM.

![Architecture](doc/img/riscv_datapath.png)

---

## Performance Metrics (CPI & Speedup)

Based on the execution trace of the test program (`tb/imem.hex`):

| Metric | Value | Description / Calculation |
|---|---|---|
| **Instructions Executed (I)** | **7** | `ADDI` (2), `ADD` (2), `SUB` (1), `AND` (1), `OR` (1) |
| **Total Cycles to Completion (C)** | **11** | Pipeline starts at cycle 1, last instruction retires at cycle 11 |
| **CPI (Cycles Per Instruction)** | **1.57** | `C / I = 11 / 7 ≈ 1.57` (approaches ~1.0 for large instruction streams) |
| **Speedup vs. Single-Cycle** | **3.18×** | `T_single / T_pipe = 35τ / 11τ ≈ 3.18×` (theoretical max: 5.0×) |

### Performance Analysis Highlights
- **Forwarding Effectiveness**: Data forwarding (EX-EX & MEM-EX) resolves RAW dependencies dynamically with **0 stall cycles**.
- **Pipeline Latency**: The baseline 4-cycle pipeline fill latency causes initial overhead for short programs, yielding a CPI of 1.57 for 7 instructions.
- **Speedup Calculation**: A single-cycle processor requires clock cycle duration `T_single_clk = 5τ` (covering all 5 stage delays). Pipelining reduces cycle time to `T_pipe_clk = τ`, giving a 3.18× speedup on this workload.

---

## Module Hierarchy

```
tb_riscv_pipeline              (tb/tb.v)
└── riscv_pipeline             (rtl/riscv_pipeline.v)   ← top RTL
    ├── if_id                  (rtl/if_id.v)             ← IF/ID register
    ├── regfile                (rtl/regfile.v)           ← 32×32 register file
    ├── id_ex                  (rtl/id_ex.v)             ← ID/EX register
    ├── alu                    (rtl/alu.v)               ← ALU
    ├── ex_mem                 (rtl/ex_mem.v)            ← EX/MEM register
    ├── cache_l1               (rtl/cache_l1.v)          ← L1 data cache
    ├── cache_l2               (rtl/cache_l2.v)          ← L2 data cache
    ├── memory                 (rtl/memory.v)            ← Synchronous SRAM
    ├── mem_wb                 (rtl/mem_wb.v)            ← MEM/WB register
    └── HazardDetect           (rtl/hazard_detect.v)     ← Stall/flush control
```

---

## Pipeline Stages

### IF — Instruction Fetch
- 32-bit **PC register**, resets to `0x00000000`.
- `pc_write_en` from `HazardDetect` freezes the PC on any stall.
- `pc_src_sel` chooses between **PC+4** (normal) and `ex_branch_target` (taken branch).
- Drives `imem_addr`; receives `imem_rdata` from the external instruction ROM.

### ID — Instruction Decode

Purely combinational decode inside `riscv_pipeline.v`:

| Signal | Source bits | Meaning |
|--------|-------------|---------|
| `id_rs1` | `[19:15]` | Source register 1 |
| `id_rs2` | `[24:20]` | Source register 2 |
| `id_rd`  | `[11:7]`  | Destination register |
| `id_imm` | sign-ext | I-type imm (ALU/Load); B-type imm (branch, bit[0]=0) |
| `id_branch` | `op==1100011` | BEQ flag |
| `id_memread` | `op==0000011` | Load flag |
| `id_memwrite` | `op==0100011` | Store flag |
| `id_use_imm` | `op==0010011` | ADDI/ANDI/ORI flag |
| `id_regwrite` | `!(memwrite OR branch)` | Enable WB write |

**Register file** (`regfile.v`): 32×32-bit, synchronous write, async active-low reset, `x0` hardwired to 0 on read.

**ALU control** (decoded in ID, carried through ID/EX):

| Format | funct3 | funct7   | Operation |
|--------|--------|----------|-----------|
| R-type | 000    | 0000000  | ADD |
| R-type | 000    | 0100000  | SUB |
| R/I    | 111    | —        | AND |
| R/I    | 110    | —        | OR  |
| I-type | 000    | —        | ADD (ADDI) |

### EX — Execute

**Forwarding** (resolves EX-EX and MEM-EX RAW hazards without stalling):

```
rs1 forwarding priority:
  1. MEM stage:  ex_regwrite && mem_rd == ex_rs1  →  mem_alu_result
  2. WB  stage:  wb_regwrite && wb_rd  == ex_rs1  →  wb_wb_data
  3. Default:                                     →  ex_rs1_data
```
Same logic for rs2.

**ALU** (`alu.v`): `alucntl[2:0]` selects ADD (000) / SUB (001) / AND (010) / OR (011).

**Branch**: `ex_branch_taken = ex_branch & zero_flag`. Target = `ex_pc + ex_imm` (B-type imm is already a signed byte offset with bit[0]=0 — no shift needed).

### MEM — Memory / Cache

The MEM stage drives the cache hierarchy with a valid/ready handshake:

| Signal | Direction | Description |
|--------|-----------|-------------|
| `l1_req_{valid,addr,we,wdata}` | Core → L1 | Load/store request |
| `l1_resp_{rdata,valid}` | L1 → Core | Read data response |
| `l1_stall / proc_stall` | L1 → Hazard | Stall pipeline on miss |
| `lower_req_*` | L1 → L2 | Forwarded miss to L2 |
| `lower_rsp_*` | L2 → L1 | Fill data from L2 |
| `mem_cmd_*` | L2 → SRAM | SRAM access on L2 miss |
| `mem_rsp_*` | SRAM → L2 | SRAM response + `rd_valid` |

> **Note**: `cache_l1` and `cache_l2` are currently **combinational pass-throughs** (always-hit). The interface is fully wired; real hit/miss logic can be dropped in without touching any other module.

### WB — Write Back

Selects `wb_wb_data = mem_memread ? mem_mem_rdata : mem_alu_result` and writes it to the register file at `wb_rd` when `wb_regwrite` is asserted.

---

## Hazard Detection

`HazardDetect` (`hazard_detect.v`) — pure combinational `always @*`. Outputs:

| Output | Effect |
|--------|--------|
| `pc_write` | 0 = freeze PC |
| `if_id_write` | 0 = freeze IF/ID register |
| `if_id_flush` | 1 = clear IF/ID (insert NOP) |
| `id_ex_flush` | 1 = clear ID/EX (insert bubble) |
| `pc_src` | 1 = redirect PC to branch target |

**Load-use hazard** — `ex_memread && (ex_rd == id_rs1 || ex_rd == id_rs2)`:
→ freeze PC + IF/ID, bubble EX (1 stall cycle)

**Branch hazard** — `ex_branch` asserted:
→ hold PC + IF/ID for 1 cycle; if taken, also flush IF/ID and redirect PC

**Cache-miss stall** — `mem_stall` (= `l1_stall`) asserted:
→ same action as load-use stall

---

## Pipeline Registers

All four registers (`if_id`, `id_ex`, `ex_mem`, `mem_wb`) share the same control interface:

| Port | Function |
|------|----------|
| `clk`, `rst_n` | Clock (posedge), active-low async reset |
| `write_enable` | 0 = hold current value (stall) |
| `flush` | 1 = write all-zeros (NOP bubble) |

| Register | Carries |
|----------|---------|
| IF/ID  | PC, instruction word |
| ID/EX  | Control bits, rs1/rs2 data, rd, immediate, PC |
| EX/MEM | Control bits, ALU result, store data, rd |
| MEM/WB | Control bits, ALU result, load data, rd |

---

## Supported Instructions

| Group | Instructions |
|-------|-------------|
| Integer immediate | `ADDI`, `ANDI`, `ORI` |
| Integer register  | `ADD`, `SUB`, `AND`, `OR` |
| Memory            | `LW`, `SW` |
| Branch            | `BEQ` |

---

## Project Files

```
riscv_pipeline_cache/
├── README.md
├── rtl/
│   ├── riscv_pipeline.v   ← top-level, all stages wired
│   ├── if_id.v            ← IF/ID pipeline register
│   ├── id_ex.v            ← ID/EX pipeline register
│   ├── ex_mem.v           ← EX/MEM pipeline register
│   ├── mem_wb.v           ← MEM/WB pipeline register
│   ├── regfile.v          ← 32×32 register file
│   ├── alu.v              ← ALU (ADD/SUB/AND/OR)
│   ├── hazard_detect.v    ← stall/flush controller
│   ├── imem.v             ← instruction ROM loader
│   ├── imem.hex           ← default test program
│   ├── cache_l1.v         ← L1 cache (pass-through)
│   ├── cache_l2.v         ← L2 cache (pass-through)
│   └── memory.v           ← synchronous SRAM
├── tb/
│   ├── tb.v               ← testbench + assertions
│   └── imem.hex           ← test program (runtime)
└── doc/img/
    └── riscv_datapath.png
```

---

## Signal Prefix Convention

| Prefix | Stage |
|--------|-------|
| `id_`      | ID stage / ID/EX inputs |
| `ex_`      | EX stage / EX/MEM inputs |
| `mem_`     | MEM stage / MEM/WB inputs |
| `wb_`      | WB stage → register file |
| `l1_`      | Core ↔ L1 interface |
| `l2_`      | L1 ↔ L2 interface |
| `mem_cmd_` | L2 → SRAM commands |
| `mem_rsp_` | SRAM → L2 responses |

---

## Simulation

```bash
# Compile (from project root)
iverilog -o sim.vvp -I rtl \
    rtl/alu.v rtl/cache_l1.v rtl/cache_l2.v rtl/ex_mem.v \
    rtl/hazard_detect.v rtl/id_ex.v rtl/if_id.v rtl/imem.v \
    rtl/mem_wb.v rtl/memory.v rtl/regfile.v rtl/riscv_pipeline.v \
    tb/tb.v

# Run
vvp sim.vvp

# Waveforms (optional)
gtkwave tb_riscv_pipeline.vcd
```

Expected after 80 cycles:
```
--------------------------------------------------
      REGISTER CHECK PASSED SUCCESSFULLY!
--------------------------------------------------
```

### Test Program (`tb/imem.hex`)

7 instructions that exercise ADD, SUB, AND, OR plus the forwarding path:

| Instruction | Assembly | Expected |
|-------------|----------|----------|
| 1 | `addi x1, x0, 1`  | x1 = 1 |
| 2 | `addi x2, x0, 2`  | x2 = 2 |
| 3 | `add  x3, x1, x2` | x3 = 3 |
| 4 | `sub  x4, x1, x2` | x4 = 0xFFFFFFFF |
| 5 | `and  x5, x2, x3` | x5 = 2 |
| 6 | `or   x6, x1, x2` | x6 = 3 |
| 7 | `add  x7, x3, x1` | x7 = 4 |

---

## Design Notes

- **No branch predictor** — 1 stall cycle per branch; taken branches flush IF/ID.
- **B-type immediate** already encodes a byte offset (bit[0]=0), so no left-shift at branch target calculation.
- **Load-use** needs 1 bubble; all other RAW hazards are resolved by forwarding.
- **x0** always reads as 0 (combinational override in regfile).
- **Cache modules** are pass-through stubs — interface is fully wired for future replacement.
- Everything is **Verilog-2001** — no `logic`, `always_ff`, or any SystemVerilog features.

---

*Educational use. Free to modify and extend.*

## Support

<a href="https://www.buymeacoffee.com/saivarshithm"><img src="https://img.buymeacoffee.com/button-api/?text=Buy%20me%20a%20coffee&amp;emoji=&amp;slug=saivarshithm&amp;button_colour=5F7FFF&amp;font_colour=ffffff&amp;font_family=Cookie&amp;outline_colour=000000&amp;coffee_colour=FFDD00" alt="Buy saivarshithm a coffee" width="210"></a>
