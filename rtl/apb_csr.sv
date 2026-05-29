module apb_csr (
    input logic clk,
    input logic rst_n,
    
    input logic done_i,
    input logic busy_i,
    input logic overflow_i,
    input logic singular_i,

    input logic psel,
    input logic penable,
    input logic pwrite,
    input logic [7:0] paddr,
    input logic [31:0] pwdata,

    output logic [31:0] prdata,

    output logic pready,
    output logic pslverr,

    output logic [1:0] op_o,
    output logic start_pulse_o
);
    logic status_reg;

    // =========================================================
    // APB State Machine Definitions
    // =========================================================
    typedef enum logic [1:0] {
        IDLE   = 2'b00,
        SETUP  = 2'b01,
        ACCESS = 2'b10
    } apb_state_e;

    apb_state_e state_q, state_d;

    // =========================================================
    // Register addresses
    // =========================================================
    localparam logic [7:0] REG_OP_ADDR     = 8'h00;
    localparam logic [7:0] REG_CTRL_ADDR   = 8'h04;
    localparam logic [7:0] REG_STATUS_ADDR = 8'h08;

    // =========================================================
    // State Transitions
    // =========================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q <= IDLE;
        end else begin
            state_q <= state_d;
        end
    end

    always_comb begin
        state_d = state_q;
        case (state_q)
            IDLE: begin
                if (psel && !penable) begin
                    state_d = SETUP;
                end
            end
            SETUP: begin
                if (psel && penable) begin
                    state_d = ACCESS;
                end else if (!psel) begin
                    state_d = IDLE;
                end
            end
            ACCESS: begin
                if (pready) begin
                    if (psel && !penable) begin
                        state_d = SETUP; // Back-to-back transfer setup phase
                    end else begin
                        state_d = IDLE;
                    end
                end
            end
            default: state_d = IDLE;
        endcase
    end

    // =========================================================
    // APB Handshake / Error Outputs
    // =========================================================
    // Ready is asserted high to complete transfers during the ACCESS phase
    assign pready = (state_q == ACCESS);

    // Invalid address error checked during the active phases
    always_comb begin
        pslverr = 1'b0;
        if (state_q == ACCESS) begin
            if (!(paddr == REG_OP_ADDR ||
                  paddr == REG_CTRL_ADDR ||
                  paddr == REG_STATUS_ADDR)) begin
                pslverr = 1'b1;
            end
        end
    end

    // =========================================================
    // WRITE logic (Committed in the ACCESS phase)
    // =========================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            op_o          <= 2'b00;
            start_pulse_o <= 1'b0;
        end else begin
            start_pulse_o <= 1'b0; // Auto-clear

            if (state_q == ACCESS && pwrite && pready && !pslverr) begin
                case (paddr)
                    REG_OP_ADDR: begin
                        op_o <= pwdata[1:0];
                    end

                    REG_CTRL_ADDR: begin
                        if (pwdata[0]) begin
                            start_pulse_o <= 1'b1;
                        end
                    end
                endcase
            end
        end
    end

    // =========================================================
    // READ logic (Driven during the ACCESS phase)
    // =========================================================
    always_comb begin
        prdata = 32'b0;

        if (state_q == ACCESS && !pwrite) begin
            case (paddr)
                REG_OP_ADDR: begin
                    prdata = {{30{1'b0}}, op_o};
                end

                REG_CTRL_ADDR: begin
                    prdata = 32'b0;
                end

                REG_STATUS_ADDR: begin
                    prdata = {
                        28'b0,
                        singular_i,
                        status_reg,
                        busy_i,
                        done_i
                    };
                end

                default: begin
                    prdata = 32'b0;
                end
            endcase
        end
    end

    // =========================================================
    // Status Register Logic
    // =========================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            status_reg <= 1'b0;
        end else if (start_pulse_o) begin
            status_reg <= 1'b0; // Clear on start
        end else if (overflow_i) begin
            status_reg <= 1'b1; // Latch the overflow
        end
    end

endmodule