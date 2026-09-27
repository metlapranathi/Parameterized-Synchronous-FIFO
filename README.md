# Parameterized Synchronous FIFO

A beginner-friendly but interview-oriented SystemVerilog implementation of a **parameterized synchronous FIFO (First-In, First-Out)** with configurable data width and depth.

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
- GTKWave waveform analysis
- Practical verification screenshots

This README is intentionally detailed. It is both the **GitHub documentation** for the project and a **study/interview document** for understanding how the FIFO works internally.

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [What Is a FIFO?](#2-what-is-a-fifo)
3. [Why FIFOs Are Used](#3-why-fifos-are-used)
4. [Project Goal](#4-project-goal)
5. [What Does Synchronous FIFO Mean?](#5-what-does-synchronous-fifo-mean)
6. [Synchronous vs Asynchronous FIFO](#6-synchronous-vs-asynchronous-fifo)
7. [FIFO Architecture](#7-fifo-architecture)
8. [FIFO Memory](#8-fifo-memory)
9. [Write Pointer](#9-write-pointer)
10. [Read Pointer](#10-read-pointer)
11. [Why Two Pointers Are Required](#11-why-two-pointers-are-required)
12. [Occupancy Counter](#12-occupancy-counter)
13. [Parameterized Width Calculation](#13-parameterized-width-calculation)
14. [Empty Logic](#14-empty-logic)
15. [Full Logic](#15-full-logic)
16. [Accepted Write and Accepted Read](#16-accepted-write-and-accepted-read)
17. [Normal Write Operation](#17-normal-write-operation)
18. [Normal Read Operation](#18-normal-read-operation)
19. [FIFO Ordering](#19-fifo-ordering)
20. [Underflow Protection](#20-underflow-protection)
21. [Overflow Protection](#21-overflow-protection)
22. [Simultaneous Read and Write](#22-simultaneous-read-and-write)
23. [Pointer Wraparound](#23-pointer-wraparound)
24. [Reset Design](#24-reset-design)
25. [Nonblocking Assignments](#25-nonblocking-assignments)
26. [Complete RTL Operation](#26-complete-rtl-operation)
27. [Verification Philosophy](#27-verification-philosophy)
28. [Testbench Structure](#28-testbench-structure)
29. [Directed Verification Tests](#29-directed-verification-tests)
30. [Randomized Verification](#30-randomized-verification)
31. [Reference Model and Scoreboard](#31-reference-model-and-scoreboard)
32. [Why Pre-State Matters](#32-why-pre-state-matters)
33. [Final Drain](#33-final-drain)
34. [GTKWave Analysis](#34-gtkwave-analysis)
35. [Verification Results](#35-verification-results)
36. [Project Directory](#36-project-directory)
37. [Tools Used](#37-tools-used)
38. [How to Run the Project](#38-how-to-run-the-project)
39. [Interview Questions](#39-interview-questions)
40. [Key Design Lessons](#40-key-design-lessons)
41. [Project Limitations](#41-project-limitations)
42. [Future Improvements](#42-future-improvements)
43. [Resume Description](#43-resume-description)
44. [30-Second Interview Explanation](#44-30-second-interview-explanation)
45. [Detailed Interview Explanation](#45-detailed-interview-explanation)
46. [Final Project Status](#46-final-project-status)
# 1. Project Overview

This project implements a **parameterized synchronous FIFO** using SystemVerilog.

FIFO stands for:

**First-In, First-Out**

The basic rule is:

> The first piece of data written into the FIFO must be the first piece of data read from it.

The FIFO is parameterized, meaning the same RTL design can be configured for different:

- Data widths
- FIFO depths

For example:

```text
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
Reset generation
FIFO instantiation
Directed tests
Randomized test
Reference queue
Scoreboard
Error counters
VCD waveform dumping
Final PASS/FAIL reporting

The testbench is located at:

tb/fifo_tb.sv

The DUT is:

rtl/sync_fifo.sv
29. Directed Verification Tests

The testbench includes tests for:

Reset
Basic write
FIFO ordering
Empty flag
Read while empty
Full flag
Write while full
Full-to-empty
Simultaneous read/write
Empty simultaneous read/write
Full simultaneous read/write

These tests intentionally target boundary conditions.

30. Randomized Verification

After the directed tests, the testbench performs a randomized verification phase.

The randomized section executes:

1000 random cycles

During each cycle, read and write requests are generated.

The scoreboard independently determines whether those operations should actually be accepted.

This is much stronger than simply checking whether:

full == expected_full
empty == expected_empty

because the scoreboard also verifies actual data ordering.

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

The testbench compares:

DUT data_out

against:

expected_queue[0]

If they differ, the DUT has produced the wrong data.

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
34. GTKWave Analysis

The project generates:

sim/fifo_wave.vcd

GTKWave can be opened using:

GDK_BACKEND=x11 gtkwave sim/fifo_wave.vcd

The waveform is useful for visually confirming the relationship between:

clk
rst
wr_en
rd_en
data_in
data_out
full
empty

and the internal FIFO behavior.

35. Verification Results

The final clean simulation produced:

[PASS] Reset test
[PASS] Basic write test
[PASS] FIFO ordering test
[PASS] Empty flag test

[PASS] Read while empty test
[PASS] Full flag test
[PASS] Write while full test
[PASS] Full-to-empty test
[PASS] Simultaneous read/write test
[PASS] Empty simultaneous read/write test
[PASS] Full simultaneous read/write test
[PASS] Randomized scoreboard test

[PASS] ALL TESTS PASSED

The randomized test covered:

1000 random cycles

The final testbench completed successfully.

36. Project Directory

The project is organized as:

Parameterized_FIFO/
│
├── rtl/
│   └── sync_fifo.sv
│
├── tb/
│   └── fifo_tb.sv
│
├── sim/
│   ├── fifo_sim
│   ├── fifo_wave.vcd
│   └── waveform screenshots
│
├── README.md
└── interview.txt

Generated simulation files can be excluded from version control using .gitignore.

The waveform screenshots are useful project evidence and can be retained in the GitHub repository.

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

From the project directory:

cd /mnt/c/Users/prana/OneDrive/Desktop/RTL_Interview_Prep/Parameterized_FIFO

Activate the OSS CAD Suite:

oss

Compile:

iverilog -g2012 -o sim/fifo_sim rtl/sync_fifo.sv tb/fifo_tb.sv

Run:

vvp sim/fifo_sim

Expected final result:

[PASS] ALL TESTS PASSED

To view the waveform:

GDK_BACKEND=x11 gtkwave sim/fifo_wave.vcd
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

Designed a parameterized synchronous FIFO with configurable data width and depth, implementing read/write pointers, occupancy tracking, full/empty status, overflow/underflow protection, and simultaneous read/write handling. Developed a SystemVerilog verification environment with directed corner-case tests and a 1000-cycle randomized reference-model scoreboard to verify FIFO ordering, boundary behavior, and simultaneous operations.

44. 30-Second Interview Explanation

I designed a parameterized synchronous FIFO in SystemVerilog where both data width and depth are configurable. The design uses a memory array, separate read and write pointers, and an occupancy counter. Full and empty are generated from the counter. I implemented protection against underflow and overflow and also handled simultaneous read/write operations, including the special case where the FIFO is full and a read and write happen in the same cycle. For verification, I created directed corner-case tests and a 1000-cycle randomized test using an independent SystemVerilog queue as a reference-model scoreboard. I also inspected the important cases using GTKWave.

45. Detailed Interview Explanation

If an interviewer asks:

"Explain your FIFO project."

A detailed answer can be structured like this:

Step 1 — Purpose

I implemented a parameterized synchronous FIFO in SystemVerilog.

The purpose was to create a reusable FIFO whose data width and depth can be changed through parameters.

Step 2 — Architecture

The FIFO contains:

Memory
Write pointer
Read pointer
Occupancy counter
Full flag
Empty flag
Step 3 — Write operation

When:

wr_en = 1

and the FIFO is not full, the input data is written into the memory location indicated by the write pointer.

The pointer then advances.

Step 4 — Read operation

When:

rd_en = 1

and the FIFO is not empty, data is read from the memory location indicated by the read pointer.

The read pointer then advances.

Step 5 — Occupancy

The counter tracks how many entries are stored.

A write without a read increments the count.

A read without a write decrements the count.

A simultaneous accepted read and write leaves the count unchanged.

Step 6 — Boundary protection

The design prevents:

read when empty
write when full

unless a simultaneous operation makes the transaction valid.

Step 7 — Parameterization

The design calculates pointer and counter widths using $clog2.

Pointer wrapping is explicitly implemented so that non-power-of-two FIFO depths are also handled correctly.

Step 8 — Verification

I created directed tests for important corner cases.

I then performed 1000 randomized cycles using a SystemVerilog queue as an independent reference model.

The scoreboard checks the actual data returned by the DUT against the expected FIFO ordering.

Step 9 — Results

The final simulation passed all directed tests and the randomized scoreboard test.

GTKWave was also used to inspect important FIFO operations.

46. Final Project Status
RTL

Complete

The synchronous FIFO RTL has been reviewed and verified.

Testbench

Complete

Directed tests and randomized scoreboard verification are implemented.

Randomized Verification

Complete

1000 random cycles were executed successfully.

Waveform Analysis

Complete

Important FIFO scenarios were captured using GTKWave.

Documentation

Complete

This README documents the design, verification methodology, practical behavior, and interview concepts.

GitHub

The next step is to clean generated files, initialize the Git repository, create the GitHub repository, and push the completed project.

Final Takeaway

This project demonstrates the complete basic RTL workflow:

Specification
     |
     v
RTL Design
     |
     v
Testbench
     |
     v
Directed Verification
     |
     v
Randomized Verification
     |
     v
Reference Model / Scoreboard
     |
     v
Waveform Analysis
     |
     v
Documentation
     |
     v
GitHub Project

The most important concept is not simply knowing how to write a FIFO.

It is understanding why every part of the FIFO exists, how the design behaves at its boundaries, and how verification proves that the implementation behaves correctly.

That understanding is what makes this project useful for RTL design interviews. 
