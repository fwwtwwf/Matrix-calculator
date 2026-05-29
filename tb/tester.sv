import tb_pkg::*; 

module tester (
    apb_if.master     apb,
    axis_tx_if.master axis_a,
    axis_tx_if.master axis_b,
    input mailbox #(tx_packet_t) mbx, 
    output logic      test_done_o
);

    initial begin
        tx_packet_t tx;
        logic [31:0] status;
        test_done_o = 1'b0;

        apb.init();
        axis_a.init_tx();
        axis_b.init_tx();

        repeat (5) @(posedge apb.clk);
        wait (apb.rst_n == 1'b1);
        repeat (2) @(posedge apb.clk);

        $display("[%0t] [TESTER] Reset released. Starting tests...", $time);

        for (int i = 0; i < 20; i++) begin
            tx = new(); 
            tx.op = $urandom_range(0, 2);

            for (int r = 0; r < N; r++) begin
                for (int c = 0; c < N; c++) begin
                    tx.mat_a[r][c] = $random;
                    tx.mat_b[r][c] = $random;
                end
            end

            mbx.put(tx);

            apb.write(8'h00, {30'b0, tx.op});
            apb.write(8'h04, 32'h1);

            // Wait until busy_i (bit 1) is high
            do begin
                apb.read(8'h08, status);
            end while (status[1] == 1'b0);

            fork
                axis_a.send_matrix(tx.mat_a);
                axis_b.send_matrix(tx.mat_b);
            join

            // Poll the status register until busy_i (bit 1) returns to 0
            do begin
                apb.read(8'h08, status);
            end while (status[1] == 1'b1);

            repeat (2) @(posedge apb.clk);
        end

        test_done_o = 1'b1;
    end
endmodule