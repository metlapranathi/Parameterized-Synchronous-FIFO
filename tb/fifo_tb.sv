`timescale 1ns/1ps

module fifo_tb;

    // Testbench parameters
    localparam int DATA_WIDTH = 8;
    localparam int DEPTH      = 8;

    // Clock and reset
    logic clk;
    logic rst;

    // FIFO inputs
    logic                  wr_en;
    logic                  rd_en;
    logic [DATA_WIDTH-1:0] data_in;

    // FIFO outputs
    logic [DATA_WIDTH-1:0] data_out;
    
    // Reference queue used by the scoreboard
    logic [DATA_WIDTH-1:0] expected_queue[$];
    
    logic                  full;
    logic                  empty;

    // Reference-model operation decisions
    logic                  accepted_read;
    logic                  accepted_write;
    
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
    
// Clock generation: 10 ns period
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

// Apply synchronous reset
    task automatic reset_fifo;
        begin
            rst     = 1'b1;
            wr_en   = 1'b0;
            rd_en   = 1'b0;
            data_in = '0;

            repeat (2) @(posedge clk);

            rst = 1'b0;

            @(posedge clk);
        end
    endtask

// Write one data item into the FIFO
    task automatic fifo_write(input logic [DATA_WIDTH-1:0] data);
        begin
            @(negedge clk);

            wr_en   = 1'b1;
            data_in = data;

            @(posedge clk);
            #1;
            wr_en = 1'b0;
        end
    endtask

// Read one data item from the FIFO
    task automatic fifo_read(output logic [DATA_WIDTH-1:0] data);
        begin
            @(negedge clk);

            rd_en = 1'b1;

            @(posedge clk);
            #1; 

            data = data_out;

            rd_en = 1'b0;
        end
    endtask

// Main test sequence
    initial begin
        logic [DATA_WIDTH-1:0] read_data;
        int randomized_error_count;
        
        $dumpfile("sim/fifo_wave.vcd");
        $dumpvars(0, fifo_tb);
        
        // Initialize signals
        rst     = 1'b0;
        wr_en   = 1'b0;
        rd_en   = 1'b0;
        data_in = '0;

        $display("========================================");
        $display("      PARAMETERIZED FIFO TEST");
        $display("========================================");
        $display("DATA_WIDTH = %0d", DATA_WIDTH);
        $display("DEPTH      = %0d", DEPTH);

        // Reset FIFO
        reset_fifo();

        // Check reset state
        if (!empty)
            $error("FIFO should be EMPTY after reset");

        if (full)
            $error("FIFO should NOT be FULL after reset");

        $display("[PASS] Reset test");

        // Basic write test
        fifo_write(8'd10);
        fifo_write(8'd20);
        fifo_write(8'd30);
        fifo_write(8'd40);

        $display("[PASS] Basic write test");

        fifo_read(read_data);
        if (read_data !== 8'd10)
            $error("Expected 10, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd20)
            $error("Expected 20, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd30)
            $error("Expected 30, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd40)
            $error("Expected 40, got %0d", read_data);

        $display("[PASS] FIFO ordering test");

        // FIFO should now be empty
        if (!empty)
            $error("FIFO should be EMPTY after reading all data");

        $display("[PASS] Empty flag test");

        $display("========================================");
        $display("       BASIC TESTS COMPLETE");
        $display("========================================");

// ====================================================
        // CORNER CASE TESTS
        // ====================================================

        // Test 1: Read while EMPTY
        reset_fifo();

        @(negedge clk);
        rd_en = 1'b1;

        @(posedge clk);
        #1;

        if (!empty)
            $error("FIFO should remain EMPTY after invalid read");

        if (dut.count !== 0)
            $error("Count changed during invalid read");

        rd_en = 1'b0;

        $display("[PASS] Read while empty test");

        // Test 2: Fill FIFO completely
        fifo_write(8'd1);
        fifo_write(8'd2);
        fifo_write(8'd3);
        fifo_write(8'd4);
        fifo_write(8'd5);
        fifo_write(8'd6);
        fifo_write(8'd7);
        fifo_write(8'd8);

        if (!full)
            $error("FIFO should be FULL after 8 writes");

        if (dut.count !== DEPTH)
            $error("Expected count=%0d, got %0d", DEPTH, dut.count);

        $display("[PASS] Full flag test");

        // Test 3: Write while FULL
        fifo_write(8'd99);

        if (dut.count !== DEPTH)
            $error("Count changed during invalid write while full");

        if (!full)
            $error("FIFO should remain FULL after invalid write");

        $display("[PASS] Write while full test");

        // Test 4: Read all data after full
        fifo_read(read_data);
        if (read_data !== 8'd1)
            $error("Expected 1, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd2)
            $error("Expected 2, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd3)
            $error("Expected 3, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd4)
            $error("Expected 4, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd5)
            $error("Expected 5, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd6)
            $error("Expected 6, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd7)
            $error("Expected 7, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd8)
            $error("Expected 8, got %0d", read_data);

        if (!empty)
            $error("FIFO should be EMPTY after reading all entries");

        $display("[PASS] Full-to-empty test");

        // Test 5: Simultaneous READ + WRITE
        reset_fifo();

        fifo_write(8'd55);
        fifo_write(8'd66);

        @(negedge clk);

        wr_en   = 1'b1;
        rd_en   = 1'b1;
        data_in = 8'd77;

        @(posedge clk);
        #1;

        if (data_out !== 8'd55)
            $error("Expected simultaneous read data 55, got %0d", data_out);

        if (dut.count !== 2)
            $error("Count should remain 2 during simultaneous read/write");

        wr_en = 1'b0;
        rd_en = 1'b0;

        fifo_read(read_data);

        if (read_data !== 8'd66)
            $error("Expected 66 after simultaneous read/write, got %0d", read_data);

        fifo_read(read_data);

        if (read_data !== 8'd77)
            $error("Expected 77 after simultaneous read/write, got %0d", read_data);

        if (!empty)
            $error("FIFO should be EMPTY after simultaneous R/W test");

        $display("[PASS] Simultaneous read/write test");

        // Test 6: Empty + simultaneous READ/WRITE
        reset_fifo();

        @(negedge clk);

        wr_en   = 1'b1;
        rd_en   = 1'b1;
        data_in = 8'd88;

        @(posedge clk);
        #1;

        if (dut.do_write !== 1'b1)
            $error("Write SHOULD occur during empty simultaneous R/W");

        if (dut.count !== 1)
            $error("Expected count=1 after empty simultaneous R/W");

        wr_en = 1'b0;
        rd_en = 1'b0;

        fifo_read(read_data);

        if (read_data !== 8'd88)
            $error("Expected 88 after empty simultaneous R/W, got %0d", read_data);

        $display("[PASS] Empty simultaneous read/write test");

        // Test 7: FULL + simultaneous READ/WRITE
        reset_fifo();

        // Fill FIFO completely
        fifo_write(8'd1);
        fifo_write(8'd2);
        fifo_write(8'd3);
        fifo_write(8'd4);
        fifo_write(8'd5);
        fifo_write(8'd6);
        fifo_write(8'd7);
        fifo_write(8'd8);

        if (!full)
            $error("FIFO should be FULL before simultaneous R/W");

        // Read oldest item and write new item at the same time
        @(negedge clk);

        wr_en   = 1'b1;
        rd_en   = 1'b1;
        data_in = 8'd99;

        @(posedge clk);
        #1;

        if (data_out !== 8'd1)
            $error("Expected 1 during full simultaneous R/W, got %0d", data_out);

        if (dut.count !== DEPTH)
            $error("Count should remain %0d during full simultaneous R/W, got %0d",
                   DEPTH, dut.count);

        if (!full)
            $error("FIFO should remain FULL after full simultaneous R/W");

        wr_en = 1'b0;
        rd_en = 1'b0;

        // Verify remaining order: 2..8, then 99
        fifo_read(read_data);
        if (read_data !== 8'd2)
            $error("Expected 2, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd3)
            $error("Expected 3, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd4)
            $error("Expected 4, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd5)
            $error("Expected 5, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd6)
            $error("Expected 6, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd7)
            $error("Expected 7, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd8)
            $error("Expected 8, got %0d", read_data);

        fifo_read(read_data);
        if (read_data !== 8'd99)
            $error("Expected 99, got %0d", read_data);

        if (!empty)
            $error("FIFO should be EMPTY after full simultaneous R/W test");

        $display("[PASS] Full simultaneous read/write test");
        
        // Test 8: Randomized testing with reference scoreboard
        reset_fifo();
        expected_queue.delete();

        randomized_error_count = 0;

        repeat (1000) begin
            @(negedge clk);

            wr_en   = $urandom_range(0, 1);
            rd_en   = $urandom_range(0, 1);
            data_in = $urandom_range(0, 255);

            // Capture FIFO state BEFORE the clock edge.
            // Independent reference-model acceptance rules.
            accepted_read  = rd_en && (expected_queue.size() > 0);
            accepted_write = wr_en && ((expected_queue.size() < DEPTH) || accepted_read);

            @(posedge clk);
            #1;

            // A read returns the oldest item.
            if (accepted_read) begin
                if (expected_queue.size() == 0) begin
                    $error("Scoreboard error: DUT accepted a read from an empty reference queue");
                    randomized_error_count++;
                end
                else begin
                    if (data_out !== expected_queue[0]) begin
                        $error("Scoreboard mismatch: expected %0d, got %0d",
                               expected_queue[0], data_out);
                        randomized_error_count++;
                    end

                    void'(expected_queue.pop_front());
                end
            end

            // A write appends the new item after the accepted read.
            if (accepted_write)
                expected_queue.push_back(data_in);

            // The reference model must never exceed FIFO capacity.
            if (expected_queue.size() > DEPTH) begin
                $error("Scoreboard overflow: queue size=%0d, DEPTH=%0d",
                       expected_queue.size(), DEPTH);
                randomized_error_count++;
            end
        end

        // Stop all random enables before draining.
        wr_en = 1'b0;
        rd_en = 1'b0;

        // Drain remaining expected data.
        while (expected_queue.size() > 0) begin
            fifo_read(read_data);

            if (read_data !== expected_queue[0]) begin
                $error("Scoreboard drain mismatch: expected %0d, got %0d",
                       expected_queue[0], read_data);
                randomized_error_count++;
            end

            void'(expected_queue.pop_front());
        end

        if (!empty) begin
            $error("FIFO should be empty after scoreboard drain");
            randomized_error_count++;
        end

        if (randomized_error_count == 0)
            $display("[PASS] Randomized scoreboard test");
        else
            $display("[FAIL] Randomized scoreboard test: %0d error(s)",
                     randomized_error_count);
        
        $display("=======================================");
        if (randomized_error_count == 0)
            $display("[PASS] ALL TESTS PASSED");
        else
            $display("[FAIL] TESTS FAILED: %0d randomized error(s)", randomized_error_count);
        $display("=======================================");
        $finish;
    
end
endmodule
