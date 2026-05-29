`timescale 1ns / 1ps

module tb_top;
    import tb_pkg::*;

    localparam CLK_PERIOD = 10;

    logic clk;
    logic rst_n;

    initial begin
        clk = 0;
        forever #(CLK_PERIOD / 2) clk = ~clk;
    end

    initial begin
        rst_n = 1'b0;
        repeat (10) @(posedge clk);
        rst_n = 1'b1;
    end

    
    apb_if                               apb_inst (clk, rst_n);
    axis_tx_if #(.N(N), .DATA_W(DATA_W)) axis_a   (clk, rst_n);
    axis_tx_if #(.N(N), .DATA_W(DATA_W)) axis_b   (clk, rst_n);
    axis_rx_if #(.N(N), .DATA_W(DATA_W)) axis_res (clk, rst_n);

    // DUT
    matrix_calc #(
        .N      (N),
        .DATA_W (DATA_W)
    ) dut (
        .clk               (clk),
        .rst_n             (rst_n),
        
        .psel              (apb_inst.psel),
        .penable           (apb_inst.penable),
        .pwrite            (apb_inst.pwrite),
        .paddr             (apb_inst.paddr),
        .pwdata            (apb_inst.pwdata),
        .prdata            (apb_inst.prdata),
        .pready            (apb_inst.pready),
        .pslverr           (apb_inst.pslverr),

        .s_axis_a_tdata    (axis_a.tdata),
        .s_axis_a_tvalid   (axis_a.tvalid),
        .s_axis_a_tlast    (axis_a.tlast),
        .s_axis_a_tready   (axis_a.tready),

        .s_axis_b_tdata    (axis_b.tdata),
        .s_axis_b_tvalid   (axis_b.tvalid),
        .s_axis_b_tlast    (axis_b.tlast),
        .s_axis_b_tready   (axis_b.tready),

        .m_axis_res_tdata  (axis_res.tdata),
        .m_axis_res_tvalid (axis_res.tvalid),
        .m_axis_res_tlast  (axis_res.tlast),
        .m_axis_res_tready (axis_res.tready)
    );


    mailbox #(tx_packet_t) mbx = new();
    logic test_done;

    tester t_inst (
        .apb         (apb_inst.master),
        .axis_a      (axis_a.master),
        .axis_b      (axis_b.master),
        .mbx         (mbx),
        .test_done_o (test_done)
    );

    scoreboard s_inst (
        .axis_res    (axis_res.slave),
        .apb         (apb_inst.monitor), 
        .mbx         (mbx)
    );

    matrix_coverage #(.N(N), .DATA_W(DATA_W)) cov_inst (
        .apb         (apb_inst.monitor),
        .axis_a      (axis_a.monitor),
        .axis_b      (axis_b.monitor),
        .dut_state   (dut.state)
    );

    initial begin
        fork
            begin
                wait (test_done == 1'b1);
                repeat (20) @(posedge clk);
                $display("[%0t] Simulation finished successfully.", $time);
                $finish;
            end
            begin
                #200000;
                $error("[%0t] FATAL: Simulation Timeout!", $time);
                $finish;
            end
        join_any
    end

endmodule