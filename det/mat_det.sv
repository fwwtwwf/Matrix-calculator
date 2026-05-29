module mat_det #(
    parameter int N      = 4,
    parameter int DATA_W = 16
) (
    input  logic signed [DATA_W-1:0] mat_a [N][N],
    output logic signed [DATA_W-1:0] det,
    output logic                     overflow,
    output logic                     singular
);

    localparam int DET_W = DATA_W * 4 + 4;

    logic signed [DET_W-1:0] det_full;

    function automatic logic signed [DET_W-1:0] extend;
        input logic signed [DATA_W-1:0] value;
        begin
            extend = {{(DET_W-DATA_W){value[DATA_W-1]}}, value};
        end
    endfunction

    function automatic logic signed [DET_W-1:0] det2;
        input logic signed [DATA_W-1:0] a00;
        input logic signed [DATA_W-1:0] a01;
        input logic signed [DATA_W-1:0] a10;
        input logic signed [DATA_W-1:0] a11;
        begin
            det2 = extend(a00) * extend(a11)
                 - extend(a01) * extend(a10);
        end
    endfunction

    function automatic logic signed [DET_W-1:0] det3;
        input logic signed [DATA_W-1:0] a00;
        input logic signed [DATA_W-1:0] a01;
        input logic signed [DATA_W-1:0] a02;
        input logic signed [DATA_W-1:0] a10;
        input logic signed [DATA_W-1:0] a11;
        input logic signed [DATA_W-1:0] a12;
        input logic signed [DATA_W-1:0] a20;
        input logic signed [DATA_W-1:0] a21;
        input logic signed [DATA_W-1:0] a22;
        begin
            det3 = extend(a00) * det2(a11, a12, a21, a22)
                 - extend(a01) * det2(a10, a12, a20, a22)
                 + extend(a02) * det2(a10, a11, a20, a21);
        end
    endfunction

    generate
        if (N == 1) begin : gen_det_1
            always_comb begin
                det_full = extend(mat_a[0][0]);
            end
        end

        else if (N == 2) begin : gen_det_2
            always_comb begin
                det_full = det2(
                    mat_a[0][0], mat_a[0][1],
                    mat_a[1][0], mat_a[1][1]
                );
            end
        end

        else if (N == 3) begin : gen_det_3
            always_comb begin
                det_full = det3(
                    mat_a[0][0], mat_a[0][1], mat_a[0][2],
                    mat_a[1][0], mat_a[1][1], mat_a[1][2],
                    mat_a[2][0], mat_a[2][1], mat_a[2][2]
                );
            end
        end

        else if (N == 4) begin : gen_det_4
            always_comb begin
                det_full =
                    extend(mat_a[0][0]) * det3(
                        mat_a[1][1], mat_a[1][2], mat_a[1][3],
                        mat_a[2][1], mat_a[2][2], mat_a[2][3],
                        mat_a[3][1], mat_a[3][2], mat_a[3][3]
                    )
                  - extend(mat_a[0][1]) * det3(
                        mat_a[1][0], mat_a[1][2], mat_a[1][3],
                        mat_a[2][0], mat_a[2][2], mat_a[2][3],
                        mat_a[3][0], mat_a[3][2], mat_a[3][3]
                    )
                  + extend(mat_a[0][2]) * det3(
                        mat_a[1][0], mat_a[1][1], mat_a[1][3],
                        mat_a[2][0], mat_a[2][1], mat_a[2][3],
                        mat_a[3][0], mat_a[3][1], mat_a[3][3]
                    )
                  - extend(mat_a[0][3]) * det3(
                        mat_a[1][0], mat_a[1][1], mat_a[1][2],
                        mat_a[2][0], mat_a[2][1], mat_a[2][2],
                        mat_a[3][0], mat_a[3][1], mat_a[3][2]
                    );
            end
        end

        else begin : gen_unsupported_n
            always_comb begin
                det_full = '0;
            end
        end
    endgenerate

    always_comb begin
        det      = det_full[DATA_W-1:0];
        singular = det_full == '0;

        overflow = det_full[DET_W-1:DATA_W] !=
                   {(DET_W-DATA_W){det_full[DATA_W-1]}};
    end

endmodule