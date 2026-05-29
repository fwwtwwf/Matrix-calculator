module axis_rx #(
    parameter N      = 4,
    parameter DATA_W = 16
) (
    input  logic                     clk,
    input  logic                     rst_n,

    input  logic signed [DATA_W-1:0] s_tdata,
    input  logic                     s_tvalid,
    input  logic                     s_tlast,
    output logic                     s_tready,

    input  logic                     flush,

    output logic signed [DATA_W-1:0] mat [N][N],
    output logic                     recv_done
);

    localparam TOTAL = N * N;
    localparam CNT_W = $clog2(TOTAL);

    logic [CNT_W-1:0] cnt;
    logic [$clog2(N)-1:0] row, col;

    logic buf_full;
    assign s_tready = !buf_full;

    // Separation of asynchronous reset and synchronous clear (flush)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt       <= '0;
            row       <= '0;
            col       <= '0;
            buf_full  <= 1'b0;
            recv_done <= 1'b0;
        end else if (flush) begin
            cnt       <= '0;
            row       <= '0;
            col       <= '0;
            buf_full  <= 1'b0;
            recv_done <= 1'b0;
        end else begin
            recv_done <= 1'b0;

            if (s_tvalid && s_tready) begin
                mat[row][col] <= s_tdata;

                // Pack row and columns
                if (col == N-1) begin
                    col <= '0;
                    row <= row + 1'b1;
                end else begin
                    col <= col + 1'b1;
                end

                cnt <= cnt + 1'b1;

                // Packet completion check
                // If s_tlast is asserted, the packet terminates (AXI-Stream standard)
                // If we reach the expected count, the packet also terminates
                if (s_tlast || (cnt == TOTAL - 1)) begin
                    buf_full  <= 1'b1;
                    recv_done <= 1'b1;
                end
            end
        end
    end

endmodule