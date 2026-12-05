# Parameterized Synchronous FIFO

A parameterized, single-clock FIFO implemented in SystemVerilog and verified with a self-checking testbench using Icarus Verilog.

The design supports configurable data width and depth. It uses separate read and write pointers, an occupancy counter, full/empty status flags, and explicit pointer wraparound. The verification environment combines directed corner-case tests with a 1,000-cycle randomized, queue-based scoreboard.

## Project highlights

- Parameterized `DATA_WIDTH` and `DEPTH`
- Synchronous, active-high reset
- Separate read and write pointers
- Occupancy counter with `full` and `empty` flags
- Protection against reads while empty and writes while full
- Simultaneous accepted read/write support, including at full occupancy
- Explicit pointer wraparound for non-power-of-two depths
- Registered read output
- Directed corner-case tests and randomized data-integrity checking
- SystemVerilog queue-based reference model and scoreboard
- Final drain to check remaining data
- GTKWave inspection captures for important operations and parameter configurations

## Architecture

The FIFO contains the following main elements:

| Element | Purpose |
|---|---|
| `memory[0:DEPTH-1]` | Stores `DEPTH` words, each `DATA_WIDTH` bits wide |
| `wr_ptr` | Selects the location for the next accepted write |
| `rd_ptr` | Selects the oldest valid word for the next accepted read |
| `count` | Tracks the number of valid entries, from 0 through `DEPTH` |
| `full` | Asserted when `count == DEPTH` |
| `empty` | Asserted when `count == 0` |
| `data_out` | Registered output updated on an accepted read |

### Interface

| Signal | Direction | Description |
|---|---|---|
| `clk` | Input | Common clock for read and write operations |
| `rst` | Input | Synchronous, active-high reset |
| `wr_en` | Input | Write request |
| `rd_en` | Input | Read request |
| `data_in` | Input | Input data word |
| `data_out` | Output | Registered read data |
| `full` | Output | Indicates that the FIFO is at capacity |
| `empty` | Output | Indicates that the FIFO has no valid entries |

### Parameters

| Parameter | Meaning | Default |
|---|---|---:|
| `DATA_WIDTH` | Number of bits in each data word | 8 |
| `DEPTH` | Number of words the FIFO can store | 8 |

The default memory payload capacity is `8 × 8 = 64` bits. This figure describes the memory array only; it does not include the pointer, counter, or output-register storage.

## Operation and acceptance rules

The design distinguishes an external request from an operation that the FIFO actually accepts.

```systemverilog
assign empty = (count == 0);
assign full  = (count == DEPTH);

assign do_read  = rd_en && !empty;
assign do_write = wr_en && (!full || do_read);
```

The acceptance rules are:

| Pre-edge condition | Requests | Accepted operation | Occupancy after the edge |
|---|---|---|---|
| Empty | Read only | Neither | 0 |
| Empty | Read + write | Write only | 1 |
| Partially occupied | Read + write | Both | Unchanged |
| Full | Write only | Neither | `DEPTH` |
| Full | Read + write | Both | `DEPTH` |

The occupancy counter increments for an accepted write only, decrements for an accepted read only, and holds when both or neither operations are accepted.

**Full simultaneous read/write implementation detail:** At full occupancy, the read and write pointers can refer to the same memory location. In this RTL's behavioral simulation, the registered read obtains the old word because the sequential logic uses nonblocking assignments. A physical SRAM or FPGA block RAM can have a specific read-during-write mode (for example, read-first, write-first, or no-change). The selected memory primitive and its configuration must be checked before assuming that hardware has identical behavior.

## Verification

The self-checking testbench is `tb/fifo_tb.sv`. It includes:

- Reset and reset-while-nonempty checks
- Basic write/read ordering
- Read-while-empty protection
- Fill-to-full, rejected write, and ordered drain
- Partial-occupancy simultaneous read/write
- Simultaneous read/write requests while empty
- Simultaneous read/write while full
- 1,000 randomized cycles using a SystemVerilog queue as the reference model
- Post-edge checks for `empty`, `full`, DUT `count`, pointer ranges, and reference-queue capacity
- Final drain of the remaining expected data
- A common error counter for directed and randomized checks

The scoreboard predicts whether operations are accepted using the reference queue's **pre-edge occupancy**. For an accepted simultaneous read/write, it checks and removes the old front item before appending the newly written item. This models FIFO ordering and the full-occupancy replacement case.

### Reported simulation configurations

| `DATA_WIDTH` | `DEPTH` | Randomized cycles | Reported errors | Result |
|---:|---:|---:|---:|---|
| 8 | 8 | 1,000 | 0 | PASS |
| 8 | 5 | 1,000 | 0 | PASS |
| 16 | 5 | 1,000 | 0 | PASS |
| 8 | 1 | 1,000 | 0 | PASS |

At `DEPTH=1`, the testbench skips the partial-occupancy simultaneous test because that particular directed scenario requires at least three entries. The other applicable directed tests and the randomized scoreboard still run.

These results describe the four configurations tested. They are not exhaustive proof for every possible parameter combination or every possible input sequence.

## Waveform evidence

The VCD traces and GTKWave screenshots are kept in the root-level `sim_results/` directory. The screenshots below highlight representative operations and parameter configurations.

### Non-power-of-two pointer wraparound

![Depth-five pointer wraparound](sim_results/fifo_depth5_wraparound.png)

This capture is intended to illustrate pointer wraparound for `DEPTH=5`, where the valid pointer sequence is `0, 1, 2, 3, 4, 0`.

### Full simultaneous read/write

![Full simultaneous read and write](sim_results/fifo_full_simultaneous_read_write.png)

This capture shows the full-occupancy read/write case. Check the accepted-operation signals, pointer movement, occupancy, and output data together.

### Read rejected while empty

![Read rejected while empty](sim_results/read_rejected_empty.png)

This capture highlights that a read request while empty is not accepted and must not advance the read pointer or reduce occupancy.

### Partial simultaneous read/write

![Partial simultaneous read and write](sim_results/Simultaneous_read_write.png)

This capture highlights an accepted read and write in the same cycle while the FIFO is partially occupied. The occupancy remains unchanged.

### Wider data configuration

![16-bit data configuration](sim_results/fifo_16bit_data.png)

This capture provides waveform evidence for the `DATA_WIDTH=16`, `DEPTH=5` configuration.

### Minimum-depth configuration

![Depth-one FIFO operation](sim_results/fifo_depth1_operation.png)

This capture provides waveform evidence for the `DATA_WIDTH=8`, `DEPTH=1` configuration.

Additional captures are available in `sim_results/`:

- `fifo_reset_initial_state.png`
- `fifo_normal_write.png`
- `fifo_normal_read.png`
- `fifo_full.png`
- `write_rejected_full.png`
- `fifo_empty_simultaneous_read_write.png`
- `fifo_pointer_wraparound.png`

The image links assume these files are committed in the repository's root-level `sim_results/` folder. GitHub paths are case-sensitive; preserve the capital `S` in `Simultaneous_read_write.png`.

## Run the simulation

Run the commands from the repository root in an environment with Icarus Verilog installed. The commands below place compiled simulation executables in `sim/`. Create the output directories first.

```bash
mkdir -p sim sim_results
```

### Default configuration: `DATA_WIDTH=8`, `DEPTH=8`

```bash
iverilog -g2012 -Wall -s fifo_tb \
  -o sim/fifo_sim \
  rtl/sync_fifo.sv tb/fifo_tb.sv
vvp sim/fifo_sim
```

### Non-power-of-two depth: `DATA_WIDTH=8`, `DEPTH=5`

```bash
iverilog -g2012 -Wall -s fifo_tb \
  -P fifo_tb.DEPTH=5 \
  -o sim/fifo_sim_d5 \
  rtl/sync_fifo.sv tb/fifo_tb.sv
vvp sim/fifo_sim_d5
```

### Wider data and non-power-of-two depth: `DATA_WIDTH=16`, `DEPTH=5`

```bash
iverilog -g2012 -Wall -s fifo_tb \
  -P fifo_tb.DEPTH=5 \
  -P fifo_tb.DATA_WIDTH=16 \
  -o sim/fifo_sim_d5_w16 \
  rtl/sync_fifo.sv tb/fifo_tb.sv
vvp sim/fifo_sim_d5_w16
```

### Minimum depth: `DATA_WIDTH=8`, `DEPTH=1`

```bash
iverilog -g2012 -Wall -s fifo_tb \
  -P fifo_tb.DEPTH=1 \
  -o sim/fifo_sim_d1 \
  rtl/sync_fifo.sv tb/fifo_tb.sv
vvp sim/fifo_sim_d1
```

Each run should be checked for the testbench's final all-tests-passed message and zero reported errors. At `DEPTH=1`, the partial-occupancy simultaneous test is expected to be reported as skipped.

### Open a waveform in GTKWave

The following command is for the WSL + OSS CAD Suite environment used for this project. Run it from the repository root and use a VCD filename that exists in `sim_results/`.

```bash
GDK_BACKEND=x11 /home/prana/oss-cad-suite/bin/gtkwave \
  sim_results/fifo_wave_d5_w8.vcd
```

Other available configuration-specific traces include:

- `sim_results/fifo_wave.vcd` — `DATA_WIDTH=8`, `DEPTH=8`
- `sim_results/fifo_wave_d5_w8.vcd` — `DATA_WIDTH=8`, `DEPTH=5`
- `sim_results/fifo_wave_d5_w16.vcd` — `DATA_WIDTH=16`, `DEPTH=5`
- `sim_results/fifo_wave_d1_w8.vcd` — `DATA_WIDTH=8`, `DEPTH=1`

If a VCD is not present after running a simulation, check the `$dumpfile` path in the testbench and open the file from the directory where the testbench actually wrote it.

## Repository structure

```text
Parameterized-Synchronous-FIFO/
├── rtl/
│   └── sync_fifo.sv
├── tb/
│   └── fifo_tb.sv
├── sim/
│   └── compiled simulation executables (local build outputs)
├── sim_results/
│   ├── GTKWave screenshots
│   └── VCD waveform traces
├── README.md
└── FIFO_Project_Study_Guide.md
```

Compiled simulator executables are local build outputs and are not required to understand the RTL or reproduce the simulation. Keep the source, documentation, selected waveform screenshots, and any VCD traces you intentionally want to share. Avoid committing compiled executables unless you have a specific reason.

## Design scope and limitations

- This is a synchronous FIFO with one clock; it is not an asynchronous FIFO.
- No Gray-coded pointers, synchronizers, or clock-domain-crossing logic are implemented.
- Reset is synchronous and active-high.
- The memory array is not reset; reset clears the logical FIFO state and `data_out`.
- The output is registered; this is not a show-ahead interface.
- There are no almost-full/almost-empty flags or separate overflow/underflow status outputs.
- No UVM environment, SystemVerilog assertions, functional coverage, formal verification, synthesis, timing, area, power, or PPA results are included.
- Full simultaneous read/write behavior must be checked against the read-during-write behavior of the target physical memory.

## Interview preparation

For the detailed architecture and RTL walkthrough, clock-edge examples, testbench and queue-scoreboard explanation, waveform interpretation, design limitations, interview questions, and coding practice, see:

**[FIFO Project Study Guide](FIFO_Project_Study_Guide.md)**

### 30-second project explanation

> I implemented a parameterized synchronous FIFO in SystemVerilog with configurable data width and depth. It uses a memory array, separate read and write pointers, and an occupancy counter to generate full and empty flags. The design rejects reads while empty and writes while full, and supports simultaneous accepted reads and writes. I verified it with directed corner cases and a 1,000-cycle randomized queue-based scoreboard across four width/depth configurations, all with zero reported errors. I also inspected GTKWave captures for important operations and parameter configurations.
