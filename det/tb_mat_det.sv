module tb_mat_det;

    localparam int N            = 4;
    localparam int DATA_W       = 16;
    localparam int DET_W        = DATA_W * 4 + 4;
    localparam int RANDOM_TESTS = 200;

    logic signed [DATA_W-1:0] mat_a [N][N];

    logic signed [DATA_W-1:0] det;
    logic                     overflow;
    logic                     singular;

    int tests_total;
    int tests_failed;

    mat_det #(
        .N(N),
        .DATA_W(DATA_W)
    ) dut (
        .mat_a(mat_a),
        .det(det),
        .overflow(overflow),
        .singular(singular)
    );

    function automatic logic signed [DET_W-1:0] extend;
        input logic signed [DATA_W-1:0] value;
        begin
            extend = {{(DET_W-DATA_W){value[DATA_W-1]}}, value};
        end
    endfunction

    function automatic logic signed [DET_W-1:0] reference_det2;
        input logic signed [DATA_W-1:0] a00;
        input logic signed [DATA_W-1:0] a01;
        input logic signed [DATA_W-1:0] a10;
        input logic signed [DATA_W-1:0] a11;
        begin
            reference_det2 =
                extend(a00) * extend(a11)
              - extend(a01) * extend(a10);
        end
    endfunction

    function automatic logic signed [DET_W-1:0] reference_det3;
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
            reference_det3 =
                extend(a00) * reference_det2(a11, a12, a21, a22)
              - extend(a01) * reference_det2(a10, a12, a20, a22)
              + extend(a02) * reference_det2(a10, a11, a20, a21);
        end
    endfunction

    function automatic logic signed [DET_W-1:0] reference_det4;
        begin
            reference_det4 =
                extend(mat_a[0][0]) * reference_det3(
                    mat_a[1][1], mat_a[1][2], mat_a[1][3],
                    mat_a[2][1], mat_a[2][2], mat_a[2][3],
                    mat_a[3][1], mat_a[3][2], mat_a[3][3]
                )
              - extend(mat_a[0][1]) * reference_det3(
                    mat_a[1][0], mat_a[1][2], mat_a[1][3],
                    mat_a[2][0], mat_a[2][2], mat_a[2][3],
                    mat_a[3][0], mat_a[3][2], mat_a[3][3]
                )
              + extend(mat_a[0][2]) * reference_det3(
                    mat_a[1][0], mat_a[1][1], mat_a[1][3],
                    mat_a[2][0], mat_a[2][1], mat_a[2][3],
                    mat_a[3][0], mat_a[3][1], mat_a[3][3]
                )
              - extend(mat_a[0][3]) * reference_det3(
                    mat_a[1][0], mat_a[1][1], mat_a[1][2],
                    mat_a[2][0], mat_a[2][1], mat_a[2][2],
                    mat_a[3][0], mat_a[3][1], mat_a[3][2]
                );
        end
    endfunction

    function automatic logic reference_overflow;
        input logic signed [DET_W-1:0] value;
        begin
            reference_overflow =
                value[DET_W-1:DATA_W] !=
                {(DET_W-DATA_W){value[DATA_W-1]}};
        end
    endfunction

    task automatic clear_matrix;
        int r;
        int c;
        begin
            for (r = 0; r < N; r++) begin
                for (c = 0; c < N; c++) begin
                    mat_a[r][c] = '0;
                end
            end
        end
    endtask

    task automatic random_matrix_small;
        int r;
        int c;
        begin
            for (r = 0; r < N; r++) begin
                for (c = 0; c < N; c++) begin
                    mat_a[r][c] = $urandom_range(0, 10) - 5;
                end
            end
        end
    endtask

    task automatic random_matrix_medium;
        int r;
        int c;
        begin
            for (r = 0; r < N; r++) begin
                for (c = 0; c < N; c++) begin
                    mat_a[r][c] = $urandom_range(0, 200) - 100;
                end
            end
        end
    endtask

    task automatic random_singular_matrix;
        int r;
        int c;
        int copied_row;
        int target_row;
        begin
            random_matrix_small();

            copied_row = $urandom_range(0, N-1);
            target_row = $urandom_range(0, N-1);

            while (target_row == copied_row) begin
                target_row = $urandom_range(0, N-1);
            end

            for (c = 0; c < N; c++) begin
                mat_a[target_row][c] = mat_a[copied_row][c];
            end
        end
    endtask

    task automatic random_diagonal_matrix;
        int r;
        int c;
        begin
            clear_matrix();

            for (r = 0; r < N; r++) begin
                mat_a[r][r] = $urandom_range(1, 8);
            end
        end
    endtask

    task automatic print_matrix;
        int r;
        int c;
        begin
            for (r = 0; r < N; r++) begin
                $write("    ");

                for (c = 0; c < N; c++) begin
                    $write("%0d ", mat_a[r][c]);
                end

                $write("\n");
            end
        end
    endtask

    task automatic check_result;
        input string test_name;

        logic signed [DET_W-1:0] expected_full;
        logic signed [DATA_W-1:0] expected_det;
        logic                     expected_overflow;
        logic                     expected_singular;

        begin
            #1;

            tests_total++;

            expected_full     = reference_det4();
            expected_det      = expected_full[DATA_W-1:0];
            expected_overflow = reference_overflow(expected_full);
            expected_singular = expected_full == '0;

            if (
                det      !== expected_det      ||
                overflow !== expected_overflow ||
                singular !== expected_singular
            ) begin
                tests_failed++;

                $error("%s failed", test_name);

                $display("Matrix:");
                print_matrix();

                $display("Expected full determinant: %0d", expected_full);
                $display("Expected determinant     : %0d", expected_det);
                $display("Actual determinant       : %0d", det);

                $display("Expected overflow        : %0b", expected_overflow);
                $display("Actual overflow          : %0b", overflow);

                $display("Expected singular        : %0b", expected_singular);
                $display("Actual singular          : %0b", singular);
            end else begin
                $display("%s passed", test_name);
            end
        end
    endtask

    initial begin
        tests_total  = 0;
        tests_failed = 0;

        $display("tb_mat_det started");

        repeat (RANDOM_TESTS) begin
            random_matrix_small();
            check_result("random_small_matrix");
        end

        repeat (RANDOM_TESTS) begin
            random_matrix_medium();
            check_result("random_medium_matrix");
        end

        repeat (RANDOM_TESTS / 4) begin
            random_singular_matrix();
            check_result("random_singular_matrix");
        end

        repeat (RANDOM_TESTS / 4) begin
            random_diagonal_matrix();
            check_result("random_diagonal_matrix");
        end

        $display("Tests total : %0d", tests_total);
        $display("Tests failed: %0d", tests_failed);

        if (tests_failed == 0) begin
            $display("TEST PASSED");
        end else begin
            $display("TEST FAILED");
        end

        $finish;
    end

endmodule