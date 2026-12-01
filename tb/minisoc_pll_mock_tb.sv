`timescale 1ps/1ps

module minisoc_pll_mock_tb;

    // ========================================================
    // Sinais
    // ========================================================

    logic clk_i;
    logic rst_n_i;
    logic enable_i;
    logic [1:0] div_sel_i;

    logic sys_clk_o;
    logic locked_o;

    integer sys_edges = 0;

    // ========================================================
    // DUT
    // ========================================================

    minisoc_pll_mock dut (
        .clk_i     (clk_i),
        .rst_n_i   (rst_n_i),
        .enable_i  (enable_i),
        .div_sel_i (div_sel_i),
        .sys_clk_o (sys_clk_o),
        .locked_o  (locked_o)
    );

    // Clock de referencia: 2 GHz.
    // Periodo = 500 ps.

    initial clk_i = 1'b0;

    always #250 clk_i = ~clk_i;

    // ========================================================
    // Monitor do clock de saida
    // ========================================================

    always @(posedge sys_clk_o) begin

        sys_edges = sys_edges + 1;

        if (rst_n_i && (locked_o !== 1'b1))
            $fatal(1, "FAIL: clock liberado sem lock");

    end

    // ========================================================
    // Aguarda o estado de lock
    // ========================================================

    task automatic wait_lock(input logic expected);

        integer i;

        begin

            for (i = 0;
                 i < 40 && locked_o !== expected;
                 i = i + 1) begin

                @(posedge clk_i);
                #1;

            end

            if (locked_o !== expected)
                $fatal(1, "FAIL: timeout de LOCKED");

        end

    endtask

    // ========================================================
    // Verifica clock bloqueado
    // ========================================================

    task automatic check_stopped;

        integer edges_before;

        begin

            edges_before = sys_edges;

            repeat (12) begin

                @(posedge clk_i);
                #1;

                if (sys_clk_o !== 1'b0)
                    $fatal(1, "FAIL: clock nao bloqueado");

                if (locked_o !== 1'b0)
                    $fatal(1, "FAIL: LOCKED deveria ser zero");

            end

            if (sys_edges != edges_before)
                $fatal(1, "FAIL: clock oscilou desabilitado");

        end

    endtask

    // ========================================================
    // Verifica periodo e duty cycle
    // ========================================================

    task automatic check_period(input time expected_period);

        time t_rise;
        time t_fall;
        time t_next;

        begin

            @(posedge sys_clk_o);
            t_rise = $time;

            repeat (4) begin

                @(negedge sys_clk_o);
                t_fall = $time;

                @(posedge sys_clk_o);
                t_next = $time;

                if ((t_next - t_rise) != expected_period)
                    $fatal(1,
                        "FAIL: periodo esperado=%0d ps obtido=%0d ps",
                        expected_period, t_next - t_rise);

                if ((t_fall - t_rise) != expected_period/2)
                    $fatal(1, "FAIL: duracao do nivel alto");

                if ((t_next - t_fall) != expected_period/2)
                    $fatal(1, "FAIL: duracao do nivel baixo");

                t_rise = t_next;

            end

            $display("PASS: periodo = %0d ps", expected_period);
            $display("PASS: duty cycle = 50%%");

        end

    endtask

    // ========================================================
    // Teste individual de divisor
    // ========================================================

    task automatic test_divisor(
        input logic [1:0] sel,
        input time expected_period
    );

        begin

            @(posedge clk_i);
            #1;

            div_sel_i = sel;
            enable_i  = 1'b1;

            if (locked_o !== 1'b0)
                $fatal(1, "FAIL: PLL iniciou travado");

            wait_lock(1'b1);

            $display("PASS: PLL_LOCKED = 1");

            check_period(expected_period);

            #1;
            enable_i = 1'b0;

            wait_lock(1'b0);

            check_stopped();

            $display("PASS: PLL desabilitado");

        end

    endtask

    // ========================================================
    // Sequencia de testes
    // ========================================================

    initial begin

        rst_n_i   = 1'b0;
        enable_i  = 1'b0;
        div_sel_i = 2'b00;

        repeat (4) @(posedge clk_i);

        #1;
        rst_n_i = 1'b1;

        $display("");
        $display("TESTE 1 - Reset e PLL desabilitado");

        check_stopped();

        $display("PASS: reset e clock bloqueado");

        $display("");
        $display("TESTE 2 - Divisor /1 - 2 GHz");

        test_divisor(2'b00, 500);

        $display("");
        $display("TESTE 3 - Divisor /2 - 1 GHz");

        test_divisor(2'b01, 1000);

        $display("");
        $display("TESTE 4 - Divisor /4 - 500 MHz");

        test_divisor(2'b10, 2000);

        $display("");
        $display("TESTE 5 - Divisor /8 - 250 MHz");

        test_divisor(2'b11, 4000);

        $display("");
        $display("TESTE 6 - Reconfiguracao do divisor");

        @(posedge clk_i);
        #1;

        div_sel_i = 2'b11;
        enable_i = 1'b1;

        wait_lock(1'b1);

        check_period(4000);

        #1;

        div_sel_i = 2'b01;

        wait_lock(1'b0);

        $display("PASS: lock perdido na reconfiguracao");

        wait_lock(1'b1);

        $display("PASS: novo lock adquirido");

        check_period(1000);

        #1;
        enable_i = 1'b0;

        wait_lock(1'b0);

        check_stopped();

        $display("");
        $display("========================================");
        $display("PASS: PLL mock validado.");
        $display("========================================");

        $finish;

    end

    // Timeout global contra travamento da simulacao.

    initial begin

        #2000000;

        $fatal(1, "FAIL: timeout global");

    end

endmodule
