module sync_fifo #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH      = 8
) (
    input  logic                  clk,
    input  logic                  rst,

    input  logic                  wr_en,
    input  logic                  rd_en,
    input  logic [DATA_WIDTH-1:0] data_in,

    output logic [DATA_WIDTH-1:0] data_out,
    output logic                  full,
    output logic                  empty
);

// Automatically calculate required widths
    localparam int PTR_WIDTH   = (DEPTH <= 1) ? 1 : $clog2(DEPTH);
    localparam int COUNT_WIDTH = (DEPTH <= 1) ? 1 : $clog2(DEPTH + 1);
    
// FIFO storage
    logic [DATA_WIDTH-1:0] memory [0:DEPTH-1];

// Read and write pointers
    logic [PTR_WIDTH-1:0] wr_ptr;
    logic [PTR_WIDTH-1:0] rd_ptr;

// Number of valid entries currently stored
    logic [COUNT_WIDTH-1:0] count;

// FIFO status flags
    assign empty = (count == 0);
    assign full  = (count == DEPTH);

// Valid read and write operations
    logic do_read;
    logic do_write;

    assign do_read  = rd_en && !empty;
    assign do_write = wr_en && (!full || do_read);

// Main FIFO sequential logic
    always_ff @(posedge clk) begin
        if (rst) begin
            wr_ptr   <= '0;
            rd_ptr   <= '0;
            count    <= '0;
            data_out <= '0;
        end
        else begin
            // Write operation
            if (do_write) begin
                memory[wr_ptr] <= data_in;

                if (wr_ptr == DEPTH - 1)
                    wr_ptr <= '0;
                else
                    wr_ptr <= wr_ptr + 1'b1;
            end

            // Read operation
            if (do_read) begin
                data_out <= memory[rd_ptr];

                if (rd_ptr == DEPTH - 1)
                    rd_ptr <= '0;
                else
                    rd_ptr <= rd_ptr + 1'b1;
            end

            // Update occupancy count
            case ({do_write, do_read})
                2'b10: count <= count + 1'b1;
                2'b01: count <= count - 1'b1;
                2'b11: count <= count;
                default: count <= count;
            endcase
        end
    end

endmodule
