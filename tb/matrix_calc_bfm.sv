// =========================================================
// APB Interface
// =========================================================
interface apb_if (
    input logic clk,
    input logic rst_n
);
    logic        psel;
    logic        penable;
    logic        pwrite;
    logic [7:0]  paddr;
    logic [31:0] pwdata;
    logic [31:0] prdata;
    logic        pready;
    logic        pslverr;

    task init();
        psel    <= 1'b0;
        penable <= 1'b0;
        pwrite  <= 1'b0;
        paddr   <= '0;
        pwdata  <= '0;
    endtask

    task write(input logic [7:0] addr, input logic [31:0] data);
        @(posedge clk);
        psel    <= 1'b1;
        penable <= 1'b0;
        pwrite  <= 1'b1;
        paddr   <= addr;
        pwdata  <= data;
        
        @(posedge clk);
        penable <= 1'b1;
        
        while (!pready) begin
            @(posedge clk);
        end
        
        @(posedge clk);
        psel    <= 1'b0;
        penable <= 1'b0;
    endtask

    task read(input logic [7:0] addr, output logic [31:0] data);
        @(posedge clk);
        psel    <= 1'b1;
        penable <= 1'b0;
        pwrite  <= 1'b0;
        paddr   <= addr;
        
        @(posedge clk);
        penable <= 1'b1;
        
        while (!pready) begin
            @(posedge clk);
        end
        data = prdata;
        
        @(posedge clk);
        psel    <= 1'b0;
        penable <= 1'b0;
    endtask

    modport master (
        input  clk, rst_n, prdata, pready, pslverr,
        output psel, penable, pwrite, paddr, pwdata,
        import write, read, init
    );

    modport slave (
        input  clk, rst_n, psel, penable, pwrite, paddr, pwdata,
        output prdata, pready, pslverr
    );

    modport monitor (
        input clk, rst_n, psel, penable, pwrite, paddr, pwdata, prdata, pready, pslverr
    );
endinterface


// =========================================================
// AXI-Stream TX (Master) Interface
// =========================================================
interface axis_tx_if #(
    parameter int N = 4,
    parameter int DATA_W = 16
)(
    input logic clk,
    input logic rst_n
);
    logic signed [DATA_W-1:0] tdata;
    logic                     tvalid;
    logic                     tlast;
    logic                     tready; // Read-only for TX Master

    typedef logic signed [DATA_W-1:0] matrix_t [N][N];

    task init_tx();
        tdata  <= '0;
        tvalid <= 1'b0;
        tlast  <= 1'b0;
    endtask

    task send_matrix(input matrix_t mat);
        for (int i = 0; i < N; i++) begin
            for (int j = 0; j < N; j++) begin
                @(posedge clk);
                tvalid <= 1'b1;
                tdata  <= mat[i][j];
                tlast  <= (i == N-1 && j == N-1) ? 1'b1 : 1'b0;
                
                while (!tready) begin
                    @(posedge clk);
                end
            end
        end
        @(posedge clk);
        tvalid <= 1'b0;
        tlast  <= 1'b0;
    endtask

    modport master (
        input  clk, rst_n, tready,
        output tdata, tvalid, tlast,
        import send_matrix, init_tx
    );

    modport monitor (
        input clk, rst_n, tdata, tvalid, tlast, tready
    );
endinterface


// =========================================================
// AXI-Stream RX (Slave) Interface
// =========================================================
interface axis_rx_if #(
    parameter int N = 4,
    parameter int DATA_W = 16
)(
    input logic clk,
    input logic rst_n
);
    logic signed [DATA_W-1:0] tdata;  // Read-only for RX Slave
    logic                     tvalid; // Read-only for RX Slave
    logic                     tlast;  // Read-only for RX Slave
    logic                     tready;

    typedef logic signed [DATA_W-1:0] matrix_t [N][N];

    task init_rx();
        tready <= 1'b1;
    endtask

    task recv_matrix(output matrix_t mat);
        for (int i = 0; i < N; i++) begin
            for (int j = 0; j < N; j++) begin
                do begin
                    @(posedge clk);
                end while (!(tvalid && tready));
                mat[i][j] = tdata;
            end
        end
    endtask

    modport slave (
        input  clk, rst_n, tdata, tvalid, tlast,
        output tready,
        import recv_matrix, init_rx
    );

    modport monitor (
        input clk, rst_n, tdata, tvalid, tlast, tready
    );
endinterface