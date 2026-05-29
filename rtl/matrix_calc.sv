module matrix_calc #(
    parameter N      = 4,
    parameter DATA_W = 16
) (
    // ── System signals ─────────────────────────────────────
    input  logic        clk,
    input  logic        rst_n,

    // ── APB ───────────────────────────────────────────────────
    input  logic        psel,
    input  logic        penable,
    input  logic        pwrite,
    input  logic [7:0]  paddr,
    input  logic [31:0] pwdata,
    output logic [31:0] prdata,
    output logic        pready,
    output logic        pslverr,

    // ── AXIS A ────────────────────────────────────────────────
    input  logic signed [DATA_W-1:0] s_axis_a_tdata,
    input  logic                     s_axis_a_tvalid,
    input  logic                     s_axis_a_tlast,
    output logic                     s_axis_a_tready,

    // ── AXIS B ────────────────────────────────────────────────
    input  logic signed [DATA_W-1:0] s_axis_b_tdata,
    input  logic                     s_axis_b_tvalid,
    input  logic                     s_axis_b_tlast,
    output logic                     s_axis_b_tready,

    // ── AXIS OUT ──────────────────────────────────────────────
    output logic signed [DATA_W-1:0] m_axis_res_tdata,
    output logic                     m_axis_res_tvalid,
    output logic                     m_axis_res_tlast,
    input  logic                     m_axis_res_tready
);

    // =========================================================
    // SIGNALS
    // =========================================================
    // FSM State Definition (Moved here so it is declared before use)
    typedef enum logic [1:0] {
        IDLE,
        RECV,
        SEND
    } state_t;

    state_t state, next;

    logic [1:0] op;
    logic       start;
    logic overflow_sticky;
    logic busy, done, overflow;

    logic signed [DATA_W-1:0] mat_a [N][N];
    logic signed [DATA_W-1:0] mat_b [N][N];
    logic signed [DATA_W-1:0] mat_res [N][N];
    logic signed [DATA_W-1:0] mat_addsub [N][N];
    logic signed [DATA_W-1:0] mat_trans [N][N];

    logic recv_a_done, recv_b_done;

    logic send;

    // =========================================================
    // APB CSR Instantiation
    // =========================================================
    apb_csr csr (
        .clk(clk),
        .rst_n(rst_n),

        .psel(psel),
        .penable(penable),
        .pwrite(pwrite),
        .paddr(paddr),
        .pwdata(pwdata),
        .prdata(prdata),
        .pready(pready),
        .pslverr(pslverr),

        .op_o(op),
        .start_pulse_o(start),

        .done_i(done),
        .busy_i(busy),
        .overflow_i(overflow_sticky),
        .singular_i(1'b0)
    );

    // =========================================================
    // RX Instantiations
    // =========================================================
    axis_rx #(.N(N), .DATA_W(DATA_W)) rx_a (
        .clk(clk), 
        .rst_n(rst_n),
        .s_tdata(s_axis_a_tdata),
        .s_tvalid(s_axis_a_tvalid),
        .s_tlast(s_axis_a_tlast),
        .s_tready(s_axis_a_tready),
        .flush(start),
        .mat(mat_a),
        .recv_done(recv_a_done)
    );

    axis_rx #(.N(N), .DATA_W(DATA_W)) rx_b (
        .clk(clk), 
        .rst_n(rst_n),
        .s_tdata(s_axis_b_tdata),
        .s_tvalid(s_axis_b_tvalid),
        .s_tlast(s_axis_b_tlast),
        .s_tready(s_axis_b_tready),
        .flush(start),
        .mat(mat_b),
        .recv_done(recv_b_done)
    );

    // =========================================================
    // CALCULATION
    // =========================================================
    logic ov_addsub;

    // Sticky Overflow Latch Logic
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            overflow_sticky <= 1'b0;
        end else if (start) begin
            overflow_sticky <= 1'b0;    
        end else if (ov_addsub && (state == SEND)) begin
            overflow_sticky <= 1'b1;    
        end
    end

    mat_addsub #(.N(N), .DATA_W(DATA_W)) addsub (
        .mat_a(mat_a),
        .mat_b(mat_b),
        .sub(op == 2'b01),
        .mat_c(mat_addsub),
        .overflow(ov_addsub)
    );

    // Transpose
    mat_transpose #(.N(N), .DATA_W(DATA_W)) trans (
        .mat_a(mat_a),
        .mat_c(mat_trans)
    );

    // Result Matrix Multiplexer
    always_comb begin
        case (op)
            2'b00, 2'b01: begin
                mat_res  = mat_addsub;
                overflow = ov_addsub;
            end

            2'b10: begin
                mat_res  = mat_trans;
                overflow = 1'b0;
            end

            default: begin
                mat_res  = '{default:0};
                overflow = 1'b0;
            end
        endcase
    end

    // =========================================================
    // FSM (Definitions moved to top, state logic remains here)
    // =========================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= IDLE;
        else
            state <= next;
    end

    always_comb begin
        next = state;
        send = 1'b0;
        done = 1'b0;

        case (state)
            IDLE: begin
                if (start)
                    next = RECV;
            end

            RECV: begin
                if (recv_a_done && recv_b_done)
                    next = SEND;
            end

            SEND: begin
                send = 1'b1;

                if (m_axis_res_tvalid && m_axis_res_tready && m_axis_res_tlast) begin
                    next = IDLE;
                    done = 1'b1;
                end
            end
            
            default: next = IDLE;
        endcase
    end

    assign busy = (state != IDLE);

    // =========================================================
    // TX Instantiation
    // =========================================================
    axis_tx #(.N(N), .DATA_W(DATA_W)) tx (
        .clk(clk),
        .rst_n(rst_n),

        .send(send),
        .is_scalar(1'b0),

        .mat_in(mat_res),
        .scalar_in('0),

        .m_tdata(m_axis_res_tdata),
        .m_tvalid(m_axis_res_tvalid),
        .m_tlast(m_axis_res_tlast),
        .m_tready(m_axis_res_tready)
    );

endmodule