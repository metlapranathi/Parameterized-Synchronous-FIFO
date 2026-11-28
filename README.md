Parameterized Synchronous FIFO
A beginner-friendly but interview-oriented SystemVerilog implementation of a parameterized synchronous FIFO (First-In, First-Out) with configurable data width and depth.

The project includes:
- Parameterized FIFO RTL
- Separate read and write pointers
- Occupancy counter
- Full and empty status flags
- Overflow and underflow protection
- Simultaneous read/write support
- Explicit pointer wraparound
- Directed corner-case verification
- 1000-cycle randomized verification
- Reference-model scoreboard
- VCD waveform generation for each tested configuration
- A separate project study and interview guide
The README describes the project implementation and how to reproduce the simulations. For the detailed RTL walkthrough, scoreboard explanation, worked examples, and interview preparation, see [FIFO_Project_Study_Guide.md](FIFO_Project_Study_Guide.md). GTKWave inspection and screenshots are still pending and are not claimed as completed.
Table of Contents
1. Project Overview
2. What Is a FIFO?
3. Why FIFOs Are Used
4. Project Goal
5. What Does Synchronous FIFO Mean?
6. Synchronous vs Asynchronous FIFO
7. FIFO Architecture
8. FIFO Memory
9. Write Pointer
10. Read Pointer
11. Why Two Pointers Are Required
12. Occupancy Counter
13. Parameterized Width Calculation
14. Empty Logic
15. Full Logic
16. Accepted Write and Accepted Read
17. Normal Write Operation
18. Normal Read Operation
19. FIFO Ordering
20. Underflow Protection
21. Overflow Protection
22. Simultaneous Read and Write
23. Pointer Wraparound
24. Reset Design
25. Nonblocking Assignments
26. Complete RTL Operation
27. Verification Philosophy
28. Testbench Structure
29. Directed Verification Tests
30. Randomized Verification
31. Reference Model and Scoreboard
32. Why Pre-State Matters
33. Final Drain
34. GTKWave Analysis
35. Verification Results
36. Project Directory
37. Tools Used
38. How to Run the Project
39. Interview Questions
40. Key Design Lessons
41. Project Limitations
42. Future Improvements
43. Resume Description
44. 30-Second Interview Explanation
45. Detailed Interview Explanation
46. Final Project Status
1. Project Overview
This project implements a parameterized synchronous FIFO using SystemVerilog.

FIFO stands for:

First-In, First-Out

The basic rule is:
The first piece of data written into the FIFO must be the first piece of data read from it.

The FIFO is parameterized, meaning the same RTL design can be configured for different:
- Data widths
- FIFO depths
For example:
DATA_WIDTH = 8
DEPTH      = 8

creates a FIFO capable of storing:

8 entries × 8 bits

Another configuration could be:

DATA_WIDTH = 32
DEPTH      = 16

which creates:

16 entries × 32 bits

The RTL does not need to be rewritten for these different configurations.

2. What Is a FIFO?

A FIFO is a hardware storage structure used to temporarily hold data.

Imagine a queue at a shop.

Person A → Person B → Person C → Person D

Person A arrived first, so Person A is served first.

A FIFO works the same way:

Data A → Data B → Data C → Data D

The read order must be:

Data A
Data B
Data C
Data D

It must never become:

Data C
Data A
Data D
Data B

That would violate FIFO ordering.

Simple Hardware Example

Suppose the FIFO has four locations:

Address     Data

   0        10
   1        20
   2        30
   3        40

If the data was written in this order:

10 → 20 → 30 → 40

the data must be read in exactly the same order:

10 → 20 → 30 → 40

This is the fundamental property being verified in this project.

3. Why FIFOs Are Used

FIFOs are commonly used when two parts of a digital system need temporary buffering.

For example:

Producer
   |
   v
+-------+
| FIFO  |
+-------+
   |
   v
Consumer

The producer generates data and writes it into the FIFO.

The consumer reads data from the FIFO.

The FIFO allows data to wait temporarily when the producer and consumer are not operating in exactly the same pattern.

Common applications include:

Processor data buffering
Communication interfaces
Network data paths
Bus interfaces
Streaming data paths
Peripheral interfaces
Packet buffering
Pipeline decoupling
4. Project Goal

The goal of this project is not simply to create a memory array.

The goal is to design and verify a FIFO that correctly handles:

Normal writes
Normal reads
Empty condition
Full condition
Read while empty
Write while full
Simultaneous read/write
Simultaneous read/write while full
Simultaneous read/write while empty
Pointer wraparound
Randomized operation sequences

The verification environment independently models the expected FIFO behavior using a SystemVerilog queue.

5. What Does Synchronous FIFO Mean?

A synchronous FIFO uses one clock domain for both reading and writing.

The main operations happen on:

posedge clk

The design therefore has one clock:

             +----------------+
clk -------->| Synchronous    |
             | FIFO            |
             +----------------+

Both:

write operation
read operation

are synchronized to the same clock.

For example:

       ↑       ↑       ↑       ↑
clk ___|‾|_____|‾|_____|‾|_____|‾|___

A write request is evaluated on a rising clock edge.

A read request is evaluated on a rising clock edge.

Practical Example

Suppose:

wr_en = 1
data_in = 8'hA5

At the next rising edge:

posedge clk

the FIFO accepts the write if the FIFO is not full.

Similarly, if:

rd_en = 1

and the FIFO is not empty, a read occurs on the rising edge.

6. Synchronous vs Asynchronous FIFO

A synchronous FIFO uses the same clock for both sides.

             clk
              |
       +------+------+
       |             |
    Write          Read
       |             |
       +------+------+
              |
             FIFO

An asynchronous FIFO uses different clock domains:

write_clk                    read_clk
    |                            |
    v                            v
+--------+                  +--------+
| Write  |                  | Read   |
| Logic  |                  | Logic  |
+--------+                  +--------+
      \                       /
       \                     /
        +-------------------+
              FIFO

Asynchronous FIFOs require additional clock-domain-crossing techniques.

Typical asynchronous FIFO designs use:

Gray-coded pointers
Synchronizers
Clock-domain crossing logic

This project intentionally focuses on a synchronous FIFO so that the fundamental FIFO concepts can be understood clearly before moving to CDC-based asynchronous FIFOs.

7. FIFO Architecture

The main components of this FIFO are:

                    +----------------------+
                    |        FIFO          |
                    |                      |
 data_in ---------->|   Memory Array       |
                    |                      |
                    |   Write Pointer      |
                    |   Read Pointer       |
                    |                      |
                    |   Occupancy Counter  |
                    |                      |
                    |   Full / Empty       |
                    +----------------------+
                              |
                              v
                          data_out

The RTL contains three major state elements:

1. Memory

Stores the actual data.

2. Write pointer

Indicates where the next accepted write will occur.

3. Read pointer

Indicates where the next accepted read will occur.

There is also:

4. Occupancy counter

Tracks how many entries are currently stored.

8. FIFO Memory

The FIFO memory is declared as:

logic [DATA_WIDTH-1:0] memory [0:DEPTH-1];

This means the memory contains:

DEPTH entries

and each entry contains:

DATA_WIDTH bits

For:

DATA_WIDTH = 8
DEPTH = 8

the memory is:

memory[0] → 8 bits
memory[1] → 8 bits
memory[2] → 8 bits
memory[3] → 8 bits
memory[4] → 8 bits
memory[5] → 8 bits
memory[6] → 8 bits
memory[7] → 8 bits

Total storage:

8 × 8 = 64 bits
9. Write Pointer

The write pointer identifies where the next accepted write will place data.

Example:

wr_ptr = 0

and:

data_in = 8'h55
wr_en   = 1

At the clock edge:

memory[0] = 8'h55

Then the write pointer advances:

wr_ptr = 1

The next accepted write goes to:

memory[1]
Example

Initially:

wr_ptr = 0

Write:

A

Result:

memory[0] = A
wr_ptr = 1

Write:

B

Result:

memory[1] = B
wr_ptr = 2

Then:

memory[2] = C
wr_ptr = 3

The pointer therefore tells the FIFO where the next write belongs.

10. Read Pointer

The read pointer identifies where the next accepted read will obtain data.

Suppose:

rd_ptr = 0

and:

rd_en = 1

If the FIFO is not empty:

data_out <= memory[0]

Then:

rd_ptr = 1

The next accepted read obtains:

memory[1]
Example

Suppose:

memory[0] = A
memory[1] = B
memory[2] = C

and:

rd_ptr = 0

First read:

data_out = A
rd_ptr = 1

Second read:

data_out = B
rd_ptr = 2

Third read:

data_out = C
rd_ptr = 3

Therefore, the read pointer controls FIFO ordering.

11. Why Two Pointers Are Required

The FIFO needs to know two different locations:

Where should new data be written?

and:

Where should old data be read?

Therefore we need:

wr_ptr
rd_ptr

Example:

          FIFO Memory

       0   1   2   3   4   5   6   7
      +---+---+---+---+---+---+---+---+
      | A | B | C | D |   |   |   |   |
      +---+---+---+---+---+---+---+---+
        ^                       ^
        |                       |
      rd_ptr                  wr_ptr

The read pointer points to the oldest valid data.

The write pointer points to the next location where new data can be stored.

12. Occupancy Counter

This project also uses:

logic [COUNT_WIDTH-1:0] count;

The counter tells us how many valid entries currently exist inside the FIFO.

For example:

count = 0

means:

FIFO is empty

If:

count = 3

then three entries are stored.

For:

DEPTH = 8

the possible occupancy values are:

0 1 2 3 4 5 6 7 8

Therefore the counter must be capable of representing the value 8.

Example

Start:

count = 0

Write one item:

count = 1

Write another:

count = 2

Read one:

count = 1

Read another:

count = 0

This counter is the basis of the full and empty flags.

13. Parameterized Width Calculation

The project uses:

localparam int PTR_WIDTH =
    (DEPTH <= 1) ? 1 : $clog2(DEPTH);

For:

DEPTH = 8

we get:

$clog2(8) = 3

so:

PTR_WIDTH = 3

A 3-bit pointer can represent:

0 through 7

which is exactly the valid memory index range for depth 8.

Count Width

The counter uses:

localparam int COUNT_WIDTH =
    (DEPTH <= 1) ? 1 : $clog2(DEPTH + 1);

Notice the difference.

For:

DEPTH = 8

we need to represent:

0 through 8

Therefore:

$clog2(9) = 4

so:

COUNT_WIDTH = 4

This is why pointer width and count width are not always the same.

14. Empty Logic

The empty condition is:

assign empty = (count == 0);

Therefore:

count = 0 → empty = 1
count > 0 → empty = 0

Example:

count = 0

empty = 1

If one item is written:

count = 1

empty = 0

The FIFO is therefore prevented from performing a valid read when no data exists.

15. Full Logic

The full condition is:

assign full = (count == DEPTH);

For:

DEPTH = 8

we get:

count = 8 → full = 1
count < 8 → full = 0

Example:

count = 7
full  = 0

After one accepted write:

count = 8
full  = 1

The FIFO is now full.

16. Accepted Write and Accepted Read

An important concept in FIFO design is the difference between a request and an accepted operation.

A user may request a write:

wr_en = 1;

but the FIFO should not necessarily accept it.

The RTL defines:

assign do_write = wr_en && (!full || do_read);

Similarly:

assign do_read = rd_en && !empty;

Therefore:

wr_en

means:

I want to write.

while:

do_write

means:

The FIFO actually accepts the write.

Likewise:

rd_en

is the read request, while:

do_read

is the accepted read.

This distinction is extremely important during verification.

17. Normal Write Operation

Suppose:

FIFO depth = 8
count = 3

wr_en = 1
data_in = 8'hAA
rd_en = 0

Since the FIFO is not full:

do_write = 1

At the clock edge:

memory[wr_ptr] <= 8'hAA

Then:

wr_ptr advances
count increases from 3 to 4

So:

Before:
count = 3

After:
count = 4
18. Normal Read Operation

Suppose:

count = 4
rd_en = 1
wr_en = 0

Because the FIFO is not empty:

do_read = 1

At the clock edge:

data_out <= memory[rd_ptr]

Then:

rd_ptr advances
count decreases from 4 to 3

Therefore:

Before:
count = 4

After:
count = 3
19. FIFO Ordering

FIFO ordering is one of the most important properties of this project.

Suppose the following values are written:

11
22
33
44

The FIFO must return:

11
22
33
44

It must never return:

22
11
33
44

or:

44
33
22
11

The separate write and read pointers ensure that data is consumed in the same order in which it was accepted.

The testbench contains a dedicated FIFO ordering test to verify this behavior.

20. Underflow Protection

Underflow occurs when software or logic attempts to read from an empty FIFO.

Example:

count = 0
empty = 1
rd_en = 1

The read request exists, but there is no valid data.

The RTL prevents the read:

assign do_read = rd_en && !empty;

Since:

empty = 1

we get:

do_read = 0

Therefore:

rd_ptr does not advance
count does not decrease

This protects the FIFO from an invalid read.

21. Overflow Protection

Overflow occurs when logic attempts to write into an already full FIFO.

Example:

count = 8
full = 1
wr_en = 1
rd_en = 0

Normally:

do_write = 0

because:

full = 1

and:

do_read = 0

Therefore the new data is not accepted.

The write pointer and count remain unchanged.

This prevents the FIFO from overwriting valid unread data.

22. Simultaneous Read and Write

A FIFO may receive a read request and write request in the same clock cycle.

Example:

wr_en = 1
rd_en = 1

If both operations are accepted:

do_write = 1
do_read  = 1

Then:

write pointer advances
read pointer advances

but:

count remains unchanged

because one item entered while one item left.

The RTL explicitly handles this:

case ({do_write, do_read})
    2'b10: count <= count + 1'b1;
    2'b01: count <= count - 1'b1;
    2'b11: count <= count;
    default: count <= count;
endcase

The 2'b11 case represents simultaneous accepted read and write.

23. Pointer Wraparound

The FIFO memory is circular.

For:

DEPTH = 8

the pointer sequence is:

0 → 1 → 2 → 3 → 4 → 5 → 6 → 7 → 0 → ...

The RTL explicitly checks:

if (wr_ptr == DEPTH - 1)
    wr_ptr <= '0;
else
    wr_ptr <= wr_ptr + 1'b1;

The same concept is used for the read pointer.

Why Not Simply Let the Pointer Overflow?

For a power-of-two depth such as 8, natural binary overflow happens to produce the desired behavior:

111 → 000

However, this is not sufficient for arbitrary depths.

For example:

DEPTH = 5

Valid addresses are:

0 1 2 3 4

A 3-bit pointer could also represent:

5
6
7

but those are invalid memory locations.

Therefore explicit wraparound is important for a genuinely parameterized FIFO.

24. Reset Design

The FIFO uses a synchronous reset:

always_ff @(posedge clk) begin
    if (rst) begin
        ...
    end

The reset affects:

wr_ptr
rd_ptr
count
data_out

They are initialized to zero.

After reset:

wr_ptr   = 0
rd_ptr   = 0
count    = 0
data_out = 0

Therefore:

empty = 1
full  = 0

The FIFO starts in a known logical state.

25. Nonblocking Assignments

The sequential logic uses nonblocking assignments:

<=

For example:

count <= count + 1'b1;

Nonblocking assignments are the standard way to model clocked sequential hardware in SystemVerilog.

They ensure that all state updates triggered by a clock edge are evaluated based on the previous state and updated together.

This is especially important when:

read and write happen in the same cycle

because the FIFO must reason about the same pre-clock state for both operations.

26. Complete RTL Operation

The complete control flow can be understood as:

                  +----------------+
                  |   Clock Edge   |
                  +-------+--------+
                          |
              +-----------+-----------+
              |                       |
          Is reset active?        No reset
              |                       |
             Yes                      |
              |                       |
        Clear state                   |
                                      |
                         +------------+------------+
                         |                         |
                    Accept read?              Accept write?
                         |                         |
                         v                         v
                    Read memory              Write memory
                         |                         |
                    Advance rd_ptr          Advance wr_ptr
                         |                         |
                         +------------+------------+
                                      |
                              Update count
                                      |
                                      v
                              Next FIFO state

The design is therefore a small synchronous state machine built around:

memory
wr_ptr
rd_ptr
count
27. Verification Philosophy

Writing RTL is only half of a hardware design project.

The next question is:

How do we know the RTL actually works?

Verification answers that question.

This project uses two complementary verification approaches:

Directed verification

Specific corner cases are intentionally tested.

Randomized verification

A large number of random read/write combinations are generated and checked against an independent reference model.

This combination is useful because directed tests target known difficult situations while random testing can expose unexpected operation sequences.

28. Testbench Structure

The testbench contains:

Clock generation
Reset generation with assertion/deassertion away from the active sampling edge
FIFO instantiation
Directed tests
Randomized test
Reference queue and pre-edge acceptance model
Post-edge status/count/pointer checks during random traffic
A common check task and one global error counter
VCD waveform dumping with configuration-specific filenames
Per-test PASS/FAIL reporting and a final global PASS/FAIL result

The testbench is located at:

tb/fifo_tb.sv

The DUT is:

rtl/sync_fifo.sv
29. Directed Verification Tests

The current testbench reports the following directed test phases:

1. Reset test
2. Basic write/read ordering test
3. Reset while nonempty test
4. Read while empty test (also checks output and read-pointer hold)
5. Fill, overflow protection, wraparound, and drain test
6. Partial simultaneous read/write test (runs only when DEPTH >= 3)
7. Empty simultaneous read/write test
8. Full simultaneous read/write test

At DEPTH=1, the partial simultaneous test is intentionally skipped because the test scenario requires at least three entries. The skip is reported explicitly and does not count as a test failure.

30. Randomized Verification

The testbench executes 1000 randomized cycles for every parameter configuration. During each cycle, it generates read/write requests and input data. The scoreboard predicts acceptance using the pre-edge reference queue, compares accepted read data, updates the model by popping before pushing, and checks post-edge queue capacity, full/empty flags, the DUT count, and read/write pointer ranges.

After the 1000 cycles, the testbench drains the remaining reference queue and checks each returned word. The final result includes all directed checks, randomized checks, and final-drain checks through one global error counter.

31. Reference Model and Scoreboard

The reference model uses a SystemVerilog queue:

expected_queue[$]

Think of this queue as a perfect software FIFO.

When the DUT accepts a write:

DUT:
    write data

Reference model:
    push_back(data)

When the DUT accepts a read:

DUT:
    produces data_out

Reference model:
    expected data = expected_queue[0]

Before each active edge, the testbench predicts accepted reads and writes from the pre-edge reference-queue occupancy. For an accepted read, it saves the expected front item and compares it with the DUT's registered output after the edge. It then pops the read item before pushing a newly accepted write.

During every randomized cycle, the testbench also checks the post-edge `empty` and `full` flags against the updated queue, compares the DUT's internal `count` with the queue size, checks that both pointers remain within the valid address range, and confirms that the reference queue never exceeds the configured depth.

The reference queue—not DUT internal state—determines the expected acceptance behavior. Internal DUT state is checked only as an additional consistency/debug check.

32. Why Pre-State Matters

This was an important verification issue in the project.

The DUT determines whether a write is accepted using the FIFO state before the clock edge.

The scoreboard therefore needs to use the corresponding pre-edge state.

The testbench uses:

accepted_read =
    rd_en && (expected_queue.size() > 0);

accepted_write =
    wr_en &&
    ((expected_queue.size() < DEPTH) || accepted_read);

This correctly models the special case where the FIFO is full but a read occurs in the same cycle.

For example:

FIFO is full
wr_en = 1
rd_en = 1

The read frees one location while the write fills that location.

Therefore both operations can be accepted.

This is why the scoreboard must not blindly use only the post-edge full state.

33. Final Drain

After the randomized cycles complete, the testbench drains any remaining expected data.

This ensures that all data still stored in the reference model is eventually read and compared against the DUT.

The final drain also verifies that the FIFO eventually reaches:

empty = 1

This provides an additional check on:

Read pointer
Data ordering
Count
Empty flag
34. VCD Waveform Generation and GTKWave Inspection

The testbench generates a VCD waveform for each configuration. The filename is selected in the testbench:

- Default configuration, DATA_WIDTH=8 and DEPTH=8: `sim/fifo_wave.vcd`
- DATA_WIDTH=8 and DEPTH=5: `sim/fifo_wave_d5_w8.vcd`
- DATA_WIDTH=16 and DEPTH=5: `sim/fifo_wave_d5_w16.vcd`
- DATA_WIDTH=8 and DEPTH=1: `sim/fifo_wave_d1_w8.vcd`

For example, open the non-power-of-two depth-five waveform with:

```bash
GDK_BACKEND=x11 gtkwave sim/fifo_wave_d5_w8.vcd
Useful signals to inspect are clk, rst, wr_en, rd_en, data_in, data_out, full, empty, dut.do_read, dut.do_write, dut.wr_ptr, dut.rd_ptr, and dut.count.

The VCD files have been generated by the simulation runs. Visual inspection in GTKWave and screenshot capture have not yet been completed, so this README does not claim waveform analysis as a completed verification activity. When inspecting the waveform, focus on pointer wraparound at depth five, read/write acceptance at empty and full, and count behavior during simultaneous accepted operations.
35. Verified Simulation Results
The following results were reported by the completed Icarus Verilog runs:
DATA_WIDTH	DEPTH	Randomized cycles	Reported errors	Result
8	8	1000	0	PASS
8	5	1000	0	PASS
16	5	1000	0	PASS
8	1	1000	0	PASS


Each configuration passed the applicable directed tests and the 1000-cycle randomized scoreboard followed by a final drain. At DEPTH=1, the partial simultaneous read/write test was intentionally skipped because that scenario requires DEPTH >= 3. The other simultaneous-operation tests ran and passed.

The current testbench reports these directed phases:
- Reset
- Basic write/read ordering
- Reset while nonempty
- Read while empty, including output and read-pointer hold
- Fill, overflow protection, pointer wraparound, and drain
- Partial simultaneous read/write (DEPTH >= 3 only)
- Empty simultaneous read/write
- Full simultaneous read/write
- 1000-cycle randomized reference-model scoreboard and final drain
The final [PASS] ALL TESTS PASSED message is printed only when the global error counter is zero. Any accumulated error causes the testbench to terminate with $fatal.
36. Project Directory
The project is organized as:
Parameterized_FIFO/
├── rtl/
│   └── sync_fifo.sv
├── tb/
│   └── fifo_tb.sv
├── sim/
│   ├── fifo_sim*                 # Compiled simulation outputs
│   ├── fifo_wave.vcd             # DATA_WIDTH=8, DEPTH=8
│   ├── fifo_wave_d5_w8.vcd       # DATA_WIDTH=8, DEPTH=5
│   ├── fifo_wave_d5_w16.vcd      # DATA_WIDTH=16, DEPTH=5
│   └── fifo_wave_d1_w8.vcd       # DATA_WIDTH=8, DEPTH=1
├── README.md
└── FIFO_Project_Study_Guide.md
The waveform filenames above match the completed simulation outputs. GTKWave screenshots have not yet been captured. Generated simulator executables are local build outputs and generally should not be committed unless there is a specific reason to include them.
37. Tools Used
The project was developed using:

HDL
SystemVerilog
Simulator
Icarus Verilog
Waveform Viewer
GTKWave
Development Environment
Ubuntu / WSL
OSS CAD Suite
Version Control
Git
38. How to Run the Project

Run the commands from the project root in the OSS CAD Suite environment. Create the simulation directory first if it does not exist.
cd /mnt/c/Users/prana/OneDrive/Desktop/RTL_Interview_Prep/Parameterized_FIFO
oss
mkdir -p sim
Default configuration (DATA_WIDTH=8, DEPTH=8):
iverilog -g2012 -s fifo_tb -o sim/fifo_sim rtl/sync_fifo.sv tb/fifo_tb.sv
vvp sim/fifo_sim
Non-power-of-two depth (DATA_WIDTH=8, DEPTH=5):
iverilog -g2012 -s fifo_tb -P fifo_tb.DEPTH=5 -o sim/fifo_sim_d5 rtl/sync_fifo.sv tb/fifo_tb.sv
vvp sim/fifo_sim_d5
Different data width and non-power-of-two depth (DATA_WIDTH=16, DEPTH=5):
iverilog -g2012 -s fifo_tb -P fifo_tb.DEPTH=5 -P fifo_tb.DATA_WIDTH=16 -o sim/fifo_sim_d5_w16 rtl/sync_fifo.sv tb/fifo_tb.sv
vvp sim/fifo_sim_d5_w16
Minimum depth (DATA_WIDTH=8, DEPTH=1):
iverilog -g2012 -s fifo_tb -P fifo_tb.DEPTH=1 -o sim/fifo_sim_d1 rtl/sync_fifo.sv tb/fifo_tb.sv
vvp sim/fifo_sim_d1
For each run, the expected overall result is [PASS] ALL TESTS PASSED with zero total errors. At DEPTH=1, the testbench also prints [SKIP] Partial simultaneous test requires DEPTH >= 3; that is an intentional conditional skip, not a failure.

To inspect a generated waveform later, for example:
GDK_BACKEND=x11 gtkwave sim/fifo_wave_d5_w8.vcd
39. Interview Questions
    Q1. What is a FIFO?
A FIFO is a First-In, First-Out storage structure in which the first accepted data item is the first item returned.

Q2. Why are read and write pointers required?

The write pointer identifies where new data is stored, while the read pointer identifies where the oldest valid data is located.

Q3. How is empty detected?

In this design:

assign empty = (count == 0);
Q4. How is full detected?

In this design:

assign full = (count == DEPTH);
Q5. Why is count useful?

The occupancy counter directly tells us how many valid entries are stored and makes full/empty detection straightforward.

Q6. What is underflow?

Underflow is an attempt to read from an empty FIFO.

The design prevents this with:

do_read = rd_en && !empty;
Q7. What is overflow?

Overflow is an attempt to write into a full FIFO.

The design prevents a write when full unless a simultaneous accepted read frees a location.

Q8. What happens during simultaneous read and write?

If both operations are accepted:

write pointer advances
read pointer advances
count remains unchanged
Q9. What happens if the FIFO is full and read/write happen together?

Both can be accepted.

The read removes the oldest item while the write fills the newly available location.

Therefore occupancy remains:

DEPTH
Q10. What happens if the FIFO is empty and read/write happen together?

The read cannot be accepted because the FIFO is empty.

The write can be accepted.

Therefore the FIFO transitions from:

empty

to:

one valid entry
Q11. Why use $clog2?

$clog2 determines the minimum number of bits required to represent a range.

For example:

DEPTH = 8

$clog2(8) = 3

so a 3-bit pointer can address:

0–7
Q12. Why is count width different from pointer width?

The pointer represents memory addresses:

0–DEPTH-1

The counter represents occupancy:

0–DEPTH

Therefore the counter may require an additional bit.

Q13. Why explicitly wrap the pointer?

Explicit wrapping supports arbitrary FIFO depths, including non-power-of-two depths.

Q14. Why is the memory not reset?

Resetting every memory entry is unnecessary because count = 0 indicates that the memory contains no valid FIFO data after reset.

The first valid read cannot occur until data has been written.

Q15. Why use always_ff?

always_ff clearly indicates that the block models sequential flip-flop-based logic and provides stronger SystemVerilog coding intent.

Q16. Why use nonblocking assignments?

Nonblocking assignments model clocked state updates correctly and allow multiple registers to update based on the same previous state.

Q17. What is a scoreboard?

A scoreboard compares DUT behavior against an independent expected model.

In this project the expected model is a SystemVerilog queue.

Q18. Why use randomized verification?

Directed tests cover known scenarios.

Randomized testing explores many different combinations of reads, writes, full states, empty states, and simultaneous operations.

Q19. Why must the scoreboard consider accepted operations?

Because:

wr_en = 1

does not necessarily mean a write occurred.

Likewise:

rd_en = 1

does not necessarily mean a read occurred.

The scoreboard must model the actual FIFO acceptance rules.

Q20. What would you improve in a future version?

Possible improvements include:

SystemVerilog assertions
Functional coverage
Constrained-random stimulus
UVM-based verification
Parameter sweeps
Formal verification
Asynchronous FIFO version
CDC verification

These are future extensions and are not claimed as completed parts of this project.
40. Key Design Lessons
The most important concepts learned from this project are:
1. FIFO behavior is more than memory
The memory only stores data.

The pointers and control logic determine which data is valid and when it can be accessed.
2. Full and empty are boundary conditions
Most FIFO bugs occur around:

empty
full

and transitions into and out of those states.
3. Simultaneous operations require careful reasoning
A read and write can occur during the same clock cycle.

The count must remain unchanged when both are accepted.
4. Parameterization requires careful width handling
A design that works for:

DEPTH = 8

should also be designed carefully for non-power-of-two depths.
5. Verification must model the DUT's real acceptance rules
Requests and accepted operations are not always the same.
6. Randomized testing becomes much more powerful with a reference model
The scoreboard verifies actual data ordering rather than only control signals.
41. Project Limitations
This project intentionally focuses on a synchronous FIFO.

It does not currently implement:

Asynchronous FIFO
Clock-domain crossing
Gray-coded pointers
UVM
Formal verification
Functional coverage
FPGA hardware testing

These are possible future extensions.

The current design is intended as a strong foundational RTL and verification project for learning and interview preparation.
42. Future Improvements
A natural progression after this project would be:

Parameterized Synchronous FIFO
|
v
SystemVerilog Assertions
|
v
Functional Coverage
|
v
Constrained Random Verification
|
v
UVM Verification
|
v
Asynchronous FIFO
|
v
CDC Verification

An asynchronous FIFO would introduce concepts such as:

Separate write/read clocks
Clock-domain crossing
Gray-coded pointers
Synchronizer circuits
CDC-safe full/empty generation
43. Resume Description

Parameterized Synchronous FIFO | SystemVerilog
- Designed a parameterized synchronous FIFO with configurable data width and depth, separate read/write pointers, occupancy tracking, full/empty generation, synchronous reset, boundary protection, and explicit pointer wraparound for non-power-of-two depths.
- Developed a self-checking SystemVerilog testbench with directed corner-case tests and a 1000-cycle queue-based randomized scoreboard. Verified FIFO ordering, status flags, occupancy, pointer range, and final drain across four configurations: (DATA_WIDTH, DEPTH) = (8,8), (8,5), (16,5), and (8,1), with zero reported errors in each run.
Do not add a FIFO-specific claim of completed GTKWave waveform analysis until you have visually inspected the generated VCD files. You can add a waveform-analysis bullet after completing that check.
44. 30-Second Interview Explanation
I implemented a parameterized synchronous FIFO in SystemVerilog with configurable data width and depth. The design uses a memory array, separate read and write pointers, and an occupancy counter to generate full and empty flags. The acceptance logic blocks reads when empty and blocks writes when full, while allowing a simultaneous accepted read and write at full occupancy. I wrote a self-checking testbench with directed corner cases and a 1000-cycle randomized reference-queue scoreboard. I ran it across four width/depth configurations, including non-power-of-two depth five and minimum depth one, and all completed with zero reported errors. The testbench also checks status flags, count, and pointer ranges during random traffic.
45. Detailed Interview Explanation
If an interviewer asks:

"Explain your FIFO project."

A detailed answer can be structured like this:

Step 1 — Purpose

I implemented a parameterized synchronous FIFO in SystemVerilog. The parameters control the number of bits per word and the number of words that can be stored.

Step 2 — Architecture

The FIFO contains a memory array, a write pointer, a read pointer, an occupancy counter, and combinational full/empty flags. The read output is registered.

Step 3 — Write operation

A write request is accepted when the FIFO is not full, or when a read is also accepted on the same edge. The input data is stored at the write-pointer location, and the write pointer advances with explicit wraparound.

Step 4 — Read operation

A read request is accepted only when the FIFO is not empty. The current memory word is copied to the registered output, and the read pointer advances with explicit wraparound.

Step 5 — Occupancy

The counter increments for an accepted write only, decrements for an accepted read only, and holds when both or neither are accepted.

Step 6 — Boundary protection

A read while empty is rejected. A write while full is rejected unless a read is accepted on the same edge. If both are accepted while full, one old word is read and one new word is written, so occupancy remains at DEPTH.

Step 7 — Parameterization

The pointer width is based on $clog2(DEPTH) and the count width on $clog2(DEPTH+1), with a minimum width of one bit. The explicit wrap condition supports non-power-of-two depths such as five.

Step 8 — Verification

The testbench applies directed tests, then runs 1000 randomized cycles. It predicts accepted operations using the pre-edge reference-queue size, compares accepted read data, updates the queue by popping before pushing, and checks status flags, DUT count, pointer ranges, and queue capacity. It then drains the remaining reference data and checks the final state.

Step 9 — Results and caveats

The testbench passed four tested configurations with zero reported errors. The depth-one run intentionally skips the partial simultaneous test because that test requires at least three entries. The project has not yet been visually reviewed in GTKWave, and the full simultaneous read/write case should still be checked against the read-during-write behavior of any target physical memory primitive.
46. Final Project Status
RTL

Complete for the implemented positive-width, positive-depth synchronous FIFO behavior. No RTL change was required during this verification/documentation update.

Testbench

Complete for the current directed and randomized simulation scope. It uses race-safe reset timing, a common checker/global error counter, and conditional reporting of individual test results.

Randomized Verification

Complete for the four configurations listed in Section 35. Each run executed 1000 randomized cycles plus a final drain and reported zero errors.

Waveform Generation

Complete. The testbench generated configuration-specific VCD files for the four reported runs.

GTKWave Visual Inspection

Pending. The VCD files have not yet been visually inspected and no waveform screenshots have been captured.

Documentation

This README describes the current RTL, testbench, exact verified parameter configurations, commands, and limitations. The companion FIFO_Project_Study_Guide.md is the detailed study/interview reference.

GitHub

Before pushing the final project, confirm which generated simulation files you want to track. Keep source, documentation, and any intentionally selected waveform evidence; avoid committing compiled simulator executables.

Final Takeaway

The completed work demonstrates the RTL design and simulation verification flow:

Specification
|
v
RTL Design
|
v
Self-Checking Testbench
|
v
Directed Verification
|
v
Randomized Verification
|
v
Queue-Based Reference Model / Scoreboard
|
v
VCD Waveform Generation
|
v
Documentation

GTKWave visual inspection remains a follow-up task.
