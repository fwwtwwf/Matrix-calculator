module axis_tx #(
    parameter N      = 4,
    parameter DATA_W = 16
) (
    input  logic                     clk,
    input  logic                     rst_n,
    input  logic                     send,
    input  logic                     is_scalar,
    input  logic signed [DATA_W-1:0] mat_in [N][N],
    input  logic signed [DATA_W-1:0] scalar_in,
    output logic signed [DATA_W-1:0] m_tdata,
    output logic                     m_tvalid,
    output logic                     m_tlast,
    input  logic                     m_tready
);

    // =========================
    // COUNTERS
    // =========================
    logic [$clog2(N)-1:0] row, col;
    logic [$clog2(N*N)-1:0] cnt;

    // =========================
    // FSM
    // =========================
    typedef enum logic {
        IDLE,
        SEND
    } state_t;

    state_t state, next;

    // =========================
    // STATE REGISTER
    // =========================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= IDLE;
        else
            state <= next;
    end

    // =========================
    // COUNTERS
    // =========================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt <= 0;
            row <= 0;
            col <= 0;
        end else begin
            if (state == IDLE) begin
                cnt <= 0;
                row <= 0;
                col <= 0;
            end else if (state == SEND && m_tvalid && m_tready) begin
                cnt <= cnt + 1;

                if (col == N-1) begin
                    col <= 0;
                    row <= row + 1;
                end else begin
                    col <= col + 1;
                end
            end
        end
    end

    // =========================
    // NEXT STATE
    // =========================
    always_comb begin
        next = state;

        case (state)
            IDLE:
                if (send)
                    next = SEND;

            SEND:
                if (m_tvalid && m_tready && m_tlast)
                    next = IDLE;
        endcase
    end

    // =========================
    // OUTPUT LOGIC
    // =========================
    always_comb begin
        m_tvalid = 0;
        m_tlast  = 0;
        m_tdata  = 0;

        case (state)
            IDLE: begin
                m_tvalid = 0;
            end

            SEND: begin
                m_tvalid = 1;

                if (is_scalar) begin
                    m_tdata = scalar_in;
                    m_tlast = 1;
                end else begin
                    m_tdata = mat_in[row][col];
                    m_tlast = (cnt == N*N-1);
                end
            end
        endcase
    end

endmodule
