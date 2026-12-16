`timescale 1ps/1ps

module minisoc_spi_pll_tb;

    // ========================================================
    // Sinais
    // ========================================================

    logic clk_i;
    logic rst_n_i;

    logic spi_sclk_i;
    logic spi_cs_n_i;
    logic spi_mosi_i;
    logic spi_miso_o;

    logic pll_enable;
    logic [1:0] pll_div_sel;
    logic pll_locked;
    logic sys_clk;

    localparam logic [5:0] ADDR_SYSTEM_CONTROL = 6'h0E;
    localparam logic [5:0] ADDR_SYSTEM_STATUS  = 6'h0F;
    localparam logic [5:0] ADDR_NOP            = 6'h3F;

    // ========================================================
    // Instancia SPI
    // ========================================================

    minisoc_spi u_spi (

        .clk_i             (clk_i),
        .rst_n_i           (rst_n_i),

        .spi_sclk_i        (spi_sclk_i),
        .spi_cs_n_i        (spi_cs_n_i),
        .spi_mosi_i        (spi_mosi_i),
        .spi_miso_o        (spi_miso_o),

        .cfg_key_o         (),
        .cfg_iv_o          (),
        .cfg_counter_o     (),
        .cfg_num_blocks_o  (),
        .cfg_mode_o        (),
        .cfg_decrypt_o     (),
        .aes_start_o       (),

        .aes_busy_i        (1'b0),
        .aes_done_i        (1'b0),
        .aes_error_i       (1'b0),
        .aes_blocks_done_i (9'b0),

        .mem_sel_aes_o     (),
        .pll_enable_o      (pll_enable),
        .pll_div_sel_o     (pll_div_sel),
        .pll_locked_i      (pll_locked),
        .cdc_ready_i       (1'b1)

    );

    // ========================================================
    // Instancia PLL
    // ========================================================

    minisoc_pll_mock u_pll (

        .clk_i     (clk_i),
        .rst_n_i   (rst_n_i),
        .enable_i  (pll_enable),
        .div_sel_i (pll_div_sel),
        .locked_o  (pll_locked),
        .sys_clk_o (sys_clk)

    );

    // Clock de referencia de 2 GHz.

    initial clk_i = 1'b0;

    always #250 clk_i = ~clk_i;

    // ========================================================
    // Transferencia SPI - 40 bits, Mode 0, 25 MHz
    // ========================================================

    task automatic spi_transfer_40(
        input  logic [39:0] tx,
        output logic [39:0] rx
    );

        integer i;

        begin

            rx = 40'b0;

            spi_sclk_i = 1'b0;
            spi_cs_n_i = 1'b0;

            for (i = 39; i >= 0; i = i - 1) begin

                spi_mosi_i = tx[i];

                #20000;
                spi_sclk_i = 1'b1;

                #1000;
                rx[i] = spi_miso_o;

                #19000;
                spi_sclk_i = 1'b0;

            end

            #20000;

            spi_cs_n_i = 1'b1;
            spi_mosi_i = 1'b0;

            #40000;

        end

    endtask

    // ========================================================
    // Escrita SPI
    // ========================================================

    task automatic spi_write(
        input logic [5:0] addr,
        input logic [31:0] data
    );

        logic [39:0] rx;

        begin

            spi_transfer_40(
                {1'b0, addr, 1'b0, data},
                rx
            );

        end

    endtask

    // ========================================================
    // Leitura SPI
    // ========================================================

    task automatic spi_read(
        input  logic [5:0] addr,
        output logic [31:0] data
    );

        logic [39:0] rx;

        begin

            spi_transfer_40(
                {1'b1, addr, 1'b0, 32'b0},
                rx
            );

            spi_transfer_40(
                {1'b0, ADDR_NOP, 1'b0, 32'b0},
                rx
            );

            data = rx[31:0];

        end

    endtask

    // ========================================================
    // Consulta PLL_LOCKED via SPI
    // ========================================================

    task automatic poll_locked(input logic expected);

        logic [31:0] status;
        integer attempts;

        begin

            attempts = 0;

            spi_read(ADDR_SYSTEM_STATUS, status);

            while ((status[0] !== expected) &&
                   (attempts < 10)) begin

                attempts = attempts + 1;

                spi_read(ADDR_SYSTEM_STATUS, status);

            end

            if (status[0] !== expected)
                $fatal(1, "FAIL: PLL_LOCKED via SPI");

            $display(
                "PASS: PLL_LOCKED via SPI = %b",
                status[0]
            );

        end

    endtask

    // ========================================================
    // Medicao do clock de sistema
    // ========================================================

    task automatic check_period(
        input time expected_period
    );

        time t1;
        time t2;

        begin

            @(posedge sys_clk);

            t1 = $time;

            repeat (4) begin

                @(posedge sys_clk);

                t2 = $time;

                if ((t2 - t1) != expected_period)
                    $fatal(1,
                        "FAIL: periodo integrado incorreto");

                t1 = t2;

            end

            $display(
                "PASS: sys_clk periodo = %0d ps",
                expected_period
            );

        end

    endtask

    // ========================================================
    // Configura e verifica divisor via SPI
    // ========================================================

    task automatic test_divisor(
        input logic [1:0] sel,
        input time expected_period
    );

        logic [31:0] control;
        logic [31:0] readback;

        begin

            // Bits [3:2] = PLL_DIV_SEL
            // Bit  [1]   = PLL_ENABLE
            // Bit  [0]   = MEM_SEL_AES

            control = {28'b0, sel, 1'b1, 1'b0};

            spi_write(ADDR_SYSTEM_CONTROL, control);

            spi_read(ADDR_SYSTEM_CONTROL, readback);

            if (readback !== control)
                $fatal(1,
                    "FAIL: SYSTEM_CONTROL readback");

            if ((pll_enable !== 1'b1) ||
                (pll_div_sel !== sel))
                $fatal(1,
                    "FAIL: configuracao SPI para PLL");

            $display(
                "PASS: SYSTEM_CONTROL = %08h",
                readback
            );

            poll_locked(1'b1);

            check_period(expected_period);

            // Desabilita PLL via SPI.

            spi_write(ADDR_SYSTEM_CONTROL, 32'b0);

            poll_locked(1'b0);

            repeat (16) begin

                @(posedge clk_i);
                #1;

                if (sys_clk !== 1'b0)
                    $fatal(1,
                        "FAIL: clock nao bloqueado");

            end

            $display("PASS: PLL desabilitado via SPI");

        end

    endtask

    // ========================================================
    // Sequencia de testes
    // ========================================================

    initial begin

        rst_n_i    = 1'b0;
        spi_sclk_i = 1'b0;
        spi_cs_n_i = 1'b1;
        spi_mosi_i = 1'b0;

        #5000;

        rst_n_i = 1'b1;

        $display("");
        $display("TESTE 1 - PLL desabilitado apos reset");

        poll_locked(1'b0);

        $display("");
        $display("TESTE 2 - SPI configura PLL /1");

        test_divisor(2'b00, 500);

        $display("");
        $display("TESTE 3 - SPI configura PLL /2");

        test_divisor(2'b01, 1000);

        $display("");
        $display("TESTE 4 - SPI configura PLL /4");

        test_divisor(2'b10, 2000);

        $display("");
        $display("TESTE 5 - SPI configura PLL /8");

        test_divisor(2'b11, 4000);

        $display("");
        $display("========================================");
        $display("PASS: integracao SPI + PLL validada.");
        $display("========================================");

        $finish;

    end

    // Timeout global.

    initial begin

        #500000000;

        $fatal(1, "FAIL: timeout global");

    end

endmodule
