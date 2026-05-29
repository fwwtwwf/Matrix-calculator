import tb_pkg::*; 

module scoreboard (
    axis_rx_if.slave  axis_res,
    apb_if.monitor    apb, 
    input mailbox #(tx_packet_t) mbx
);

    initial begin
        tx_packet_t  expected_tx;
        matrix_t     actual_res;
        matrix_t     expected_res;
        bit          expected_overflow;
        bit          received_overflow;
        longint      tmp_val;

        axis_res.init_rx();

        forever begin
            mbx.get(expected_tx);
            axis_res.recv_matrix(actual_res);


            @(posedge apb.clk);
            received_overflow = tb_top.dut.overflow_sticky;

            expected_overflow = 1'b0;
            for (int r = 0; r < N; r++) begin
                for (int c = 0; c < N; c++) begin
                    if (expected_tx.op == 2'b00) begin // ADD
                        tmp_val = expected_tx.mat_a[r][c] + expected_tx.mat_b[r][c];
                        if (tmp_val > (2**(DATA_W-1) - 1) || tmp_val < -(2**(DATA_W-1))) expected_overflow = 1'b1;
                        expected_res[r][c] = tmp_val;
                    end else if (expected_tx.op == 2'b01) begin // SUB
                        tmp_val = expected_tx.mat_a[r][c] - expected_tx.mat_b[r][c];
                        if (tmp_val > (2**(DATA_W-1) - 1) || tmp_val < -(2**(DATA_W-1))) expected_overflow = 1'b1;
                        expected_res[r][c] = tmp_val;
                    end else begin // TRANSPOSE
                        expected_res[r][c] = expected_tx.mat_a[c][r];
                    end
                end
            end

            if (expected_tx.op != 2'b10 && (expected_overflow !== received_overflow)) begin
                $error("[%0t] [SCOREBOARD] Overflow Mismatch! Expected: %b, Got: %b", $time, expected_overflow, received_overflow);
            end

            if (!expected_overflow || expected_tx.op == 2'b10) begin
                for (int r = 0; r < N; r++) begin
                    for (int c = 0; c < N; c++) begin
                        if (expected_res[r][c] !== actual_res[r][c]) begin
                            $error("[%0t] [SCOREBOARD] Data Mismatch at [%0d][%0d]! Expected: %h, Got: %h", 
                                   $time, r, c, expected_res[r][c], actual_res[r][c]);
                        end
                    end
                end
            end
            
            $display("[%0t] [SCOREBOARD] Transaction verification complete.", $time);
        end
    end
endmodule