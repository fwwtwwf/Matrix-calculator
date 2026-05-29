package tb_pkg;
    localparam int N = 4;
    localparam int DATA_W = 16;

    typedef logic signed [DATA_W-1:0] matrix_t [N][N];

    class tx_packet_t;
        logic [1:0] op;
        matrix_t    mat_a;
        matrix_t    mat_b;
    endclass
endpackage