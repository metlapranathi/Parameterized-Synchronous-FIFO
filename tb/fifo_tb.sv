`timescale 1ns/1ps

module fifo_tb #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH      = 8
);

    localparam int RANDOM_CYCLES = 1000;

    logic clk;
    logic rst;

    logic                  wr_en;
    logic                  rd_en;
    logic [DATA_WIDTH-1:0] data_in;

    logic [DATA_WIDTH-1:0] data_out;
    logic                  full;
    logic                  empty;

    // Independent reference model used by the randomized scoreboard.
    logic [DATA_WIDTH-1:0] expected_queue[$];

    logic accepted_read;
    logic accepted_write;

    int error_count;
    int errors_before_test;
    int basic_words;
    int i;
    int pointer_before;

    logic [DATA_WIDTH-1:0] read_data;
    logic [DATA_WIDTH-1:0] expected_data;
    logic [DATA_WIDTH-1:0] held_data;

    // Device Under Test (DUT)
    sync_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .clk      (clk),
        .rst      (rst),
        .wr_en    (wr_en),
        .rd_en    (rd_en),
        .data_in  (data_in),
        .data_out (data_out),
        .full     (full),
        .empty    (empty)
    );

    // 10 ns clock period.
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // One checker and one global error counter for every test phase.
    task automatic check(
        input logic  condition,
        input string message
    );
        begin
            if (condition !== 1'b1) begin
                error_count++;
                $display("[ERROR] %s", message);
            end
        end
    endtask

    task automatic report_test(
        input string test_name,
        input int    previous_error_count
    );
        begin
            if (error_count == previous_error_count)
                $display("[PASS] %s", test_name);
            else
                $display("[FAIL] %s", test_name);
        end
    endtask

    // Active-high synchronous reset. Assert and deassert away from posedge.
    task automatic reset_fifo;
        begin
            @(negedge clk);
            rst     = 1'b1;
            wr_en   = 1'b0;
            rd_en   = 1'b0;
            data_in = '0;

            repeat (2) @(posedge clk);

            @(negedge clk);
            rst = 1'b0;
        end
    endtask

    // Issue one write request and let the DUT sample it at the next posedge.
    task automatic fifo_write(input logic [DATA_WIDTH-1:0] value);
        begin
            @(negedge clk);
            wr_en   = 1'b1;
            rd_en   = 1'b0;
            data_in = value;

            @(posedge clk);
            #1;
            wr_en = 1'b0;
        end
    endtask

    // Issue one read request and sample the registered output after NBA updates.
    task automatic fifo_read(output logic [DATA_WIDTH-1:0] value);
        begin
            @(negedge clk);
            wr_en = 1'b0;
            rd_en = 1'b1;

            @(posedge clk);
            #1;
            value = data_out;
            rd_en = 1'b0;
        end
    endtask

    // Issue simultaneous read and write requests on the same clock edge.
    task automatic fifo_simultaneous(
        input logic [DATA_WIDTH-1:0] write_value
    );
        begin
            @(negedge clk);
            wr_en   = 1'b1;
            rd_en   = 1'b1;
            data_in = write_value;

            @(posedge clk);
            #1;
            wr_en = 1'b0;
            rd_en = 1'b0;
        end
    endtask

    // Check externally visible status plus the internal count as a debug aid.
    // The reference queue, not DUT internals, decides expected read/write acceptance.
    task automatic check_reference_state;
        begin
            check(
                empty === (expected_queue.size() == 0),
                $sformatf("Empty mismatch: queue_size=%0d, empty=%b",
                           expected_queue.size(), empty)
            );

            check(
                full === (expected_queue.size() == DEPTH),
                $sformatf("Full mismatch: queue_size=%0d, full=%b",
                           expected_queue.size(), full)
            );

            check(
                int'(dut.count) == expected_queue.size(),
                $sformatf("Internal count mismatch: DUT=%0d, model=%0d",
                           dut.count, expected_queue.size())
            );

            check(
                int'(dut.wr_ptr) < DEPTH,
                $sformatf("Write pointer out of range: %0d", dut.wr_ptr)
            );

            check(
                int'(dut.rd_ptr) < DEPTH,
                $sformatf("Read pointer out of range: %0d", dut.rd_ptr)
            );
        end
    endtask

    // Main test sequence.
    initial begin
        // Initialize all testbench-driven signals before the first reset.
        rst          = 1'b0;
        wr_en        = 1'b0;
        rd_en        = 1'b0;
        data_in      = '0;
        error_count  = 0;
        read_data    = '0;
        expected_data = '0;
        held_data    = '0;

        if (DATA_WIDTH < 1 || DEPTH < 1)
            $fatal(1, "DATA_WIDTH and DEPTH must both be positive");

        if ((DATA_WIDTH == 8) && (DEPTH == 8))
            $dumpfile("sim/fifo_wave.vcd");
        else
            $dumpfile($sformatf("sim/fifo_wave_d%0d_w%0d.vcd", DEPTH, DATA_WIDTH));
        $dumpvars(0, fifo_tb);

        $display("========================================");
        $display("       PARAMETERIZED FIFO TEST");
        $display("========================================");
        $display("DATA_WIDTH = %0d", DATA_WIDTH);
        $display("DEPTH      = %0d", DEPTH);

        // ------------------------------------------------------------
        // Test 1: Reset behavior
        // ------------------------------------------------------------
        errors_before_test = error_count;
        reset_fifo();

        check(empty === 1'b1, "FIFO should be empty after reset");
        check(full  === 1'b0, "FIFO should not be full after reset");
        check(int'(dut.count) == 0, "Count should be zero after reset");
        check(int'(dut.wr_ptr) == 0, "Write pointer should be zero after reset");
        check(int'(dut.rd_ptr) == 0, "Read pointer should be zero after reset");
        check(data_out === '0, "data_out should be zero after reset");
        report_test("Reset test", errors_before_test);

        // ------------------------------------------------------------
        // Test 2: Basic write/read ordering
        // Use no more than four entries so this test also works at small depths.
        // ------------------------------------------------------------
        errors_before_test = error_count;
        basic_words = (DEPTH < 4) ? DEPTH : 4;

        for (i = 0; i < basic_words; i++) begin
            expected_data = 10 + (i * 10);
            fifo_write(expected_data);
        end

        check(int'(dut.count) == basic_words,
              "Count mismatch after basic writes");
        check(full === (basic_words == DEPTH),
              "Full flag mismatch after basic writes");

        for (i = 0; i < basic_words; i++) begin
            expected_data = 10 + (i * 10);
            fifo_read(read_data);
            check(read_data === expected_data,
                  $sformatf("Basic ordering mismatch: expected=%0d got=%0d",
                            expected_data, read_data));
        end

        check(empty === 1'b1, "FIFO should be empty after basic reads");
        report_test("Basic write/read ordering test", errors_before_test);

        // ------------------------------------------------------------
        // Test 3: Reset while data is stored. The FIFO becomes logically
        // empty; the memory array itself is intentionally not reset.
        // ------------------------------------------------------------
        errors_before_test = error_count;
        for (i = 0; i < ((DEPTH < 2) ? DEPTH : 2); i++) begin
            expected_data = 31 + i;
            fifo_write(expected_data);
        end
        check(
            int'(dut.count) == ((DEPTH < 2) ? DEPTH : 2),
            "Expected stored data before reset-while-nonempty"
        );

        reset_fifo();
        check(empty === 1'b1,
              "FIFO should become empty after reset while nonempty");
        check(full === 1'b0,
              "FIFO should not be full after reset while nonempty");
        check(int'(dut.count) == 0,
              "Count should clear after reset while nonempty");
        check(int'(dut.wr_ptr) == 0,
              "Write pointer should clear after reset while nonempty");
        check(int'(dut.rd_ptr) == 0,
              "Read pointer should clear after reset while nonempty");
        check(data_out === '0,
              "data_out should clear after reset while nonempty");
        report_test("Reset while nonempty test", errors_before_test);

        // ------------------------------------------------------------
        // Test 4: Read while empty; output and read pointer must hold.
        // ------------------------------------------------------------
        errors_before_test = error_count;
        held_data = data_out;
        pointer_before = int'(dut.rd_ptr);

        fifo_read(read_data);

        check(empty === 1'b1, "FIFO should remain empty after invalid read");
        check(int'(dut.count) == 0, "Count changed during read-while-empty");
        check(int'(dut.rd_ptr) == pointer_before,
              "Read pointer changed during read-while-empty");
        check(data_out === held_data,
              "data_out should hold its previous value after invalid read");
        check(read_data === held_data,
              "Read task sampled an unexpected value during invalid read");
        report_test("Read while empty test", errors_before_test);

        // ------------------------------------------------------------
        // Test 5: Fill to capacity, reject extra write, then drain in order.
        // Also exercises pointer wraparound for non-power-of-two depths.
        // ------------------------------------------------------------
        errors_before_test = error_count;
        reset_fifo();

        for (i = 0; i < DEPTH; i++) begin
            expected_data = i + 1;
            fifo_write(expected_data);
        end

        check(full === 1'b1, "FIFO should be full after DEPTH accepted writes");
        check(int'(dut.count) == DEPTH, "Count should equal DEPTH when full");

        pointer_before = int'(dut.wr_ptr);
        fifo_write('1);

        check(full === 1'b1, "FIFO should remain full after rejected write");
        check(int'(dut.count) == DEPTH,
              "Count changed during write-while-full");
        check(int'(dut.wr_ptr) == pointer_before,
              "Write pointer changed during write-while-full");

        for (i = 0; i < DEPTH; i++) begin
            expected_data = i + 1;
            fifo_read(read_data);
            check(read_data === expected_data,
                  $sformatf("Full/drain ordering mismatch: expected=%0d got=%0d",
                            expected_data, read_data));
        end

        check(empty === 1'b1, "FIFO should be empty after full drain");
        report_test("Fill, overflow protection, wraparound and drain test",
                    errors_before_test);

        // ------------------------------------------------------------
        // Test 6: Simultaneous read/write while partially occupied.
        // DEPTH must be at least 3 to start with two entries and free space.
        // ------------------------------------------------------------
        if (DEPTH >= 3) begin
            errors_before_test = error_count;
            reset_fifo();

            fifo_write(55);
            fifo_write(66);
            fifo_simultaneous(77);

            expected_data = 55;
            check(data_out === expected_data,
                  "Partial simultaneous operation should return 55");
            check(int'(dut.count) == 2,
                  "Count should remain two during partial simultaneous operation");

            fifo_read(read_data);
            expected_data = 66;
            check(read_data === expected_data,
                  "Expected 66 after partial simultaneous operation");

            fifo_read(read_data);
            expected_data = 77;
            check(read_data === expected_data,
                  "Expected 77 as newest word after partial simultaneous operation");

            check(empty === 1'b1,
                  "FIFO should be empty after partial simultaneous test");
            report_test("Partial simultaneous read/write test", errors_before_test);
        end
        else begin
            $display("[SKIP] Partial simultaneous test requires DEPTH >= 3");
        end

        // ------------------------------------------------------------
        // Test 7: Simultaneous read/write while empty.
        // The read is rejected and only the write is accepted.
        // ------------------------------------------------------------
        errors_before_test = error_count;
        reset_fifo();
        held_data = data_out;

        fifo_simultaneous(88);

        check(int'(dut.count) == 1,
              "Empty simultaneous operation should leave one stored word");
        check(empty === 1'b0,
              "FIFO should no longer be empty after accepted write");
        check(data_out === held_data,
              "Output should hold because read was rejected while empty");
        check(int'(dut.rd_ptr) == 0,
              "Read pointer should not advance during empty simultaneous operation");

        fifo_read(read_data);
        expected_data = 88;
        check(read_data === expected_data,
              "Expected 88 after empty simultaneous operation");
        check(empty === 1'b1,
              "FIFO should be empty after reading the inserted word");
        report_test("Empty simultaneous read/write test", errors_before_test);

        // ------------------------------------------------------------
        // Test 8: Simultaneous read/write while full.
        // The oldest item is read and the new item is appended.
        // ------------------------------------------------------------
        errors_before_test = error_count;
        reset_fifo();

        for (i = 0; i < DEPTH; i++) begin
            expected_data = i + 1;
            fifo_write(expected_data);
        end

        check(full === 1'b1,
              "FIFO should be full before full simultaneous read/write");

        fifo_simultaneous(99);

        expected_data = 1;
        check(data_out === expected_data,
              "Full simultaneous operation should return the oldest word");
        check(full === 1'b1,
              "FIFO should remain full after full simultaneous read/write");
        check(int'(dut.count) == DEPTH,
              "Count should remain DEPTH during full simultaneous read/write");

        for (i = 1; i < DEPTH; i++) begin
            expected_data = i + 1;
            fifo_read(read_data);
            check(read_data === expected_data,
                  $sformatf("Full simultaneous drain mismatch: expected=%0d got=%0d",
                            expected_data, read_data));
        end

        fifo_read(read_data);
        expected_data = 99;
        check(read_data === expected_data,
              "Newest replacement word should be read last");
        check(empty === 1'b1,
              "FIFO should be empty after full simultaneous test drain");
        report_test("Full simultaneous read/write test", errors_before_test);

        // ------------------------------------------------------------
        // Test 9: 1000-cycle randomized reference-model scoreboard.
        // Acceptance is predicted from PRE-EDGE reference queue occupancy.
        // ------------------------------------------------------------
        errors_before_test = error_count;
        reset_fifo();
        expected_queue.delete();

        for (i = 0; i < RANDOM_CYCLES; i++) begin
            @(negedge clk);

            wr_en   = $urandom_range(0, 1);
            rd_en   = $urandom_range(0, 1);
            data_in = $urandom; // Random 32-bit value, truncated to DATA_WIDTH.

            // Predict accepted operations using the pre-edge reference state.
            accepted_read  = rd_en && (expected_queue.size() > 0);
            accepted_write = wr_en &&
                             ((expected_queue.size() < DEPTH) || accepted_read);

            // Save the expected front word before the active edge/model update.
            if (accepted_read)
                expected_data = expected_queue[0];

            @(posedge clk);
            #1; // Allow DUT nonblocking assignments to settle.

            if (accepted_read) begin
                check(data_out === expected_data,
                      $sformatf("Random read mismatch at cycle %0d: expected=%0d got=%0d",
                                i, expected_data, data_out));
                void'(expected_queue.pop_front());
            end

            // Pop first, then append the newly accepted write.
            if (accepted_write)
                expected_queue.push_back(data_in);

            check(expected_queue.size() <= DEPTH,
                  $sformatf("Reference queue exceeded capacity at cycle %0d", i));

            // Compare post-edge DUT status with the updated reference model.
            check_reference_state();
        end

        // Stop random traffic before the final drain.
        wr_en = 1'b0;
        rd_en = 1'b0;

        while (expected_queue.size() > 0) begin
            expected_data = expected_queue[0];
            fifo_read(read_data);

            check(read_data === expected_data,
                  $sformatf("Final drain mismatch: expected=%0d got=%0d",
                            expected_data, read_data));
            void'(expected_queue.pop_front());
            check_reference_state();
        end

        check(empty === 1'b1, "FIFO should be empty after final scoreboard drain");
        check(full === 1'b0, "FIFO should not be full after final scoreboard drain");
        report_test("1000-cycle randomized scoreboard and final drain", errors_before_test);

        // ------------------------------------------------------------
        // Final result: every directed and randomized check contributes
        // to the same error_count.
        // ------------------------------------------------------------
        $display("========================================");
        if (error_count == 0) begin
            $display("[PASS] ALL TESTS PASSED");
            $display("Configuration: DATA_WIDTH=%0d DEPTH=%0d",
                     DATA_WIDTH, DEPTH);
            $display("Randomized cycles: %0d", RANDOM_CYCLES);
            $display("Total errors: %0d", error_count);
            $display("========================================");
            $finish;
        end
        else begin
            $fatal(1, "[FAIL] FIFO TESTS FAILED: %0d error(s)", error_count);
        end
    end

endmodule
