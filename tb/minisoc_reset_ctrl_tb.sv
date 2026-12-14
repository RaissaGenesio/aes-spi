`timescale 1ns/1ps

module minisoc_reset_ctrl_tb;

    logic sys_clk;
    logic rst_n;
    logic pll_locked;

    logic sys_rst_n;

    int passed = 0;


    // ========================================================
    // Device Under Test
    // ========================================================

    minisoc_reset_ctrl dut (

        .sys_clk_i    (sys_clk),
        .rst_n_i      (rst_n),
        .pll_locked_i (pll_locked),
        .sys_rst_n_o  (sys_rst_n)

    );


    // ========================================================
    // Verificacao da saida
    // ========================================================

    task automatic check_reset (
        input logic expected,
        input string description
    );

        if (sys_rst_n !== expected) begin

            $fatal(1,
                "[FAIL] %s: esperado=%b recebido=%b tempo=%0t",
                description, expected, sys_rst_n, $time);

        end

    endtask


    // ========================================================
    // Geracao manual de um ciclo de clock
    // ========================================================

    task automatic clock_cycle (
        input realtime half_period,
        input logic expected
    );

        #(half_period);

        sys_clk = 1'b1;

        #0.01;

        check_reset(expected, "Borda de subida");

        #(half_period - 0.01);

        sys_clk = 1'b0;

    endtask


    // ========================================================
    // Verificacao da liberacao em tres bordas
    // ========================================================

    task automatic check_release (
        input realtime half_period
    );

        clock_cycle(half_period, 1'b0);
        clock_cycle(half_period, 1'b0);
        clock_cycle(half_period, 1'b1);

        // Reset deve permanecer liberado.
        clock_cycle(half_period, 1'b1);

    endtask


    // ========================================================
    // Registro de testes aprovados
    // ========================================================

    task automatic pass_test (
        input string description
    );

        passed++;

        $display("[PASS] %s", description);

    endtask


    // ========================================================
    // Sequencia de testes
    // ========================================================

    initial begin

        sys_clk    = 1'b0;
        rst_n      = 1'b1;
        pll_locked = 1'b1;

        #0.1;

        // ----------------------------------------------------
        // T01 - Reset global ativo
        // ----------------------------------------------------

        rst_n = 1'b0;

        #0.1;

        check_reset(1'b0, "Reset global ativo");

        pass_test("T01 - Reset global ativo");


        // ----------------------------------------------------
        // T02 - PLL sem lock
        // ----------------------------------------------------

        pll_locked = 1'b0;
        rst_n      = 1'b1;

        #0.1;

        repeat (4)
            clock_cycle(0.25, 1'b0);

        pass_test("T02 - PLL sem lock");


        // ----------------------------------------------------
        // T03 - PLL locked sem bordas de clock
        // ----------------------------------------------------

        pll_locked = 1'b1;

        #10;

        check_reset(1'b0, "Locked sem clock");

        pass_test("T03 - Locked sem bordas de clock");


        // ----------------------------------------------------
        // T04 - Liberacao nos quatro divisores
        // ----------------------------------------------------

        for (int i = 0; i < 4; i++) begin

            pll_locked = 1'b0;

            #0.1;

            check_reset(1'b0, "Preparacao do divisor");

            pll_locked = 1'b1;

            #0.1;

            check_release(0.25 * (2 ** i));

            $display(
                "       Divisor /%0d validado",
                2 ** i);

        end

        pass_test("T04 - Liberacao nos quatro divisores");


        // ----------------------------------------------------
        // T05 - Perda de lock com clock parado
        // ----------------------------------------------------

        pll_locked = 1'b0;

        #0.1;

        check_reset(1'b0, "Perda assincrona de lock");

        pass_test("T05 - Perda de lock com clock parado");


        // ----------------------------------------------------
        // T06 - Reaquisicao
        // ----------------------------------------------------

        pll_locked = 1'b1;

        #0.1;

        check_release(0.25);

        pass_test("T06 - Reaquisicao do PLL");


        // ----------------------------------------------------
        // T07 - Reset global durante funcionamento
        // ----------------------------------------------------

        rst_n = 1'b0;

        #0.1;

        check_reset(1'b0, "Reset global assincrono");

        rst_n = 1'b1;

        #0.1;

        check_release(0.25);

        pass_test("T07 - Reset global durante funcionamento");


        // ----------------------------------------------------
        // T08 - Perda de lock durante inicializacao
        // ----------------------------------------------------

        pll_locked = 1'b0;

        #0.1;

        pll_locked = 1'b1;

        #0.1;

        clock_cycle(0.25, 1'b0);
        clock_cycle(0.25, 1'b0);

        // Interrompe antes da terceira borda.
        pll_locked = 1'b0;

        #0.1;

        check_reset(1'b0, "Inicializacao interrompida");

        pll_locked = 1'b1;

        #0.1;

        // A sequencia deve recomecar do zero.
        check_release(0.25);

        pass_test("T08 - Perda de lock durante inicializacao");


        // ----------------------------------------------------
        // T09 - PLL locked com reset global ativo
        // ----------------------------------------------------

        rst_n = 1'b0;

        #0.1;

        repeat (4)
            clock_cycle(0.25, 1'b0);

        pass_test("T09 - Locked com reset global ativo");


        // ----------------------------------------------------
        // Resultado final
        // ----------------------------------------------------

        $display("========================================");
        $display("RESET CONTROLLER: %0d/9 testes passaram", passed);
        $display("========================================");

        $finish;

    end


    // ========================================================
    // Timeout
    // ========================================================

    initial begin

        #10000;

        $fatal(1, "Timeout do testbench");

    end

endmodule
