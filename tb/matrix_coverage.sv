module matrix_coverage #(
    parameter int N      = 4,
    parameter int DATA_W = 16
)(
    apb_if.monitor      apb,
    axis_tx_if.monitor  axis_a,
    axis_tx_if.monitor  axis_b,
    input logic [1:0]   dut_state
);


    logic [1:0]                 op;
    logic                       overflow;
    logic signed [DATA_W-1:0]   a_data;
    logic signed [DATA_W-1:0]   b_data;


    logic signed [DATA_W-1:0]   full_mat_a [N][N];
    int                         element_count;
    bit                         is_matrix_a_symmetric;


    function automatic bit check_symmetric(logic signed [DATA_W-1:0] mat [N][N]);
        for (int i = 0; i < N; i++) begin
            for (int j = i + 1; j < N; j++) begin
                if (mat[i][j] !== mat[j][i]) begin
                    return 1'b0; 
                end
            end
        end
        return 1'b1; 
    endfunction


    covergroup cg_fsm;
        cp_state: coverpoint dut_state {
            bins state_idle = {2'b00}; 
            bins state_recv = {2'b01}; 
            bins state_send = {2'b10}; 
            illegal_bins invalid_state = {2'b11}; 
        }
        cp_transitions: coverpoint dut_state {
            bins idle_to_recv = (2'b00 => 2'b01);
            bins recv_to_send = (2'b01 => 2'b10);
            bins send_to_idle = (2'b10 => 2'b00);

            bins idle_hold    = (2'b00 => 2'b00);
            bins recv_hold    = (2'b01 => 2'b01); 
            bins send_hold    = (2'b10 => 2'b10); 
        }
    endgroup


    covergroup cg_op_status;
        cp_op: coverpoint op {
            bins add_op   = {2'b00};
            bins sub_op   = {2'b01};
            bins trans_op = {2'b10};
            illegal_bins invalid_ops = default;

            bins add_to_sub   = (2'b00 => 2'b01);
            bins sub_to_trans = (2'b01 => 2'b10);
            bins trans_to_add = (2'b10 => 2'b00);
            
            bins same_add   = (2'b00 => 2'b00);
            bins same_sub   = (2'b01 => 2'b01);
            bins same_trans = (2'b10 => 2'b10);
        }
        cp_ovf: coverpoint overflow {
            bins no_overflow = {1'b0};
            bins overflow    = {1'b1};
        }
        cross_op_ovf: cross cp_op, cp_ovf {
            ignore_bins trans_ovf = binsof(cp_op.trans_op) && binsof(cp_ovf.overflow);
        }
    endgroup


    covergroup cg_data_corner_cases;
        all_ops : coverpoint op {
            ignore_bins trans_op = {2'b10};
        }
        a_leg: coverpoint a_data {
            bins zero     = {0};
            bins max_pos  = { (1 << (DATA_W-1)) - 1 };
            bins max_neg  = { -(1 << (DATA_W-1)) };
        }
        b_leg: coverpoint b_data {
            bins zero     = {0};
            bins max_pos  = { (1 << (DATA_W-1)) - 1 };
            bins max_neg  = { -(1 << (DATA_W-1)) };
        }
        op_corner_cases: cross a_leg, b_leg, all_ops {
            bins add_max_pos = binsof(all_ops) intersect {2'b00} &&
                               (binsof(a_leg.max_pos) && binsof(b_leg.max_pos));
            bins add_max_neg = binsof(all_ops) intersect {2'b00} &&
                               (binsof(a_leg.max_neg) && binsof(b_leg.max_neg));
            bins sub_extreme = binsof(all_ops) intersect {2'b01} &&
                               (binsof(a_leg.max_pos) && binsof(b_leg.max_neg));
            bins add_zeros   = binsof(all_ops) intersect {2'b00} &&
                               (binsof(a_leg.zero) && binsof(b_leg.zero));
        }
    endgroup


    covergroup cg_stimulus_strength;
        cp_symmetry: coverpoint is_matrix_a_symmetric {
            bins symmetric  = {1'b1};
            bins asymmetric = {1'b0};
        }
        cp_op: coverpoint op {
            bins add_op   = {2'b00};
            bins sub_op   = {2'b01};
            bins trans_op = {2'b10};
        }
        cross_op_symmetry: cross cp_op, cp_symmetry {
            bins trans_asymmetric = binsof(cp_op.trans_op) && binsof(cp_symmetry.asymmetric);
            bins trans_symmetric  = binsof(cp_op.trans_op) && binsof(cp_symmetry.symmetric);
        }
    endgroup


    cg_fsm               c_fsm;
    cg_op_status         c_op;
    cg_data_corner_cases c_data;
    cg_stimulus_strength c_strength;

    initial begin : coverage_block
        c_fsm      = new();
        c_op       = new();
        c_data     = new();
        c_strength = new();
        
        element_count = 0;

        fork
            forever begin : fsm_state_monitor
                @(posedge apb.clk);
                if (apb.rst_n) begin
                    c_fsm.sample();
                end
            end

            forever begin : apb_write_op_monitor
                @(negedge apb.clk);
                if (apb.psel && apb.penable && apb.pready && apb.pwrite && apb.paddr == 8'h00) begin
                    op = apb.pwdata[1:0];
                end
            end

            forever begin : apb_read_status_monitor
                @(negedge apb.clk);
                if (apb.psel && apb.penable && apb.pready && !apb.pwrite && apb.paddr == 8'h08) begin
                    overflow = apb.prdata[2];
                    c_op.sample();
                end
            end

            forever begin : axis_data_monitor
                @(negedge axis_a.clk);
                if (axis_a.tvalid && axis_a.tready && axis_b.tvalid && axis_b.tready) begin
                    a_data = axis_a.tdata;
                    b_data = axis_b.tdata;
                    c_data.sample();
                end
            end

            forever begin : axis_matrix_reconstructor
                @(negedge axis_a.clk);
                if (!apb.rst_n) begin
                    element_count = 0;
                end else if (apb.psel && apb.penable && apb.pready && apb.pwrite && apb.paddr == 8'h04) begin
                    element_count = 0;
                end else if (axis_a.tvalid && axis_a.tready) begin
                    full_mat_a[element_count / N][element_count % N] = axis_a.tdata;
                    element_count++;

                    if (element_count == (N * N)) begin
                        element_count = 0;
                        is_matrix_a_symmetric = check_symmetric(full_mat_a);
                        c_strength.sample();
                    end
                end
            end
        join_none
    end : coverage_block

endmodule : matrix_coverage