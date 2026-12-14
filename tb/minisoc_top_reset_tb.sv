`timescale 1ps/1ps

module minisoc_top_reset_tb;

    logic clk;
    logic rst_n;

    logic spi_sclk;
    logic spi_cs_n;
    logic spi_mosi;
    logic spi_miso;

    logic [31:0] mem_o_data;

    logic [31:0] status;

    integer release_edges;

    localparam logic [5:0] ADDR_SYSTEM_CONTROL = 6'h0E;
    localparam logic [5:0] ADDR_SYSTEM_STATUS  = 6'h0F;
    localparam logic [5:0] ADDR_NOP            = 6'h3F;


    // ========================================================
    // DUT - MiniSoC completo
    // ========================================================

    minisoc_top dut (

        .clk        (clk),
        .rst_n      (rst_n),

        .spi_sclk   (spi_sclk),
        .spi_cs_n   (spi_cs_n),
        .spi_mosi   (spi_mosi),
        .spi_miso   (spi_miso),

        .mem_clk    (clk),
        .mem_i_data (32'b0),
        .mem_i_wr_en(1'b0),
        .mem_i_addr (10'b0),
        .mem_o_data (mem_o_data)

    );


    // ========================================================
    // Clock de referencia - 2 GHz
    // ========================================================

    initial clk = 1'b0;

    always #250 clk = ~clk;


    // ========================================================
    // Transferencia SPI - 40 bits, Mode 0
    // ========================================================

    task automatic spi_transfer_40(
        input  logic [39:0] tx,
        output logic [39:0] rx
    );

        integer i;

        begin

            rx = 40'b0;

            spi_sclk = 1'b0;
            spi_cs_n = 1'b0;

            for (i = 39; i >= 0; i = i - 1) begin

                spi_mosi = tx[i];

                #20000 begin end
                spi_sclk = 1'b1;

                #1000 begin end
                rx[i] = spi_miso;

                #19000 begin end
                spi_sclk = 1'b0;

            end

            #20000 begin end

            spi_cs_n = 1'b1;
            spi_mosi = 1'b0;

            #40000 begin end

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
        input logic [5:0] addr,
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
    // Monitor: liberacao sincronizada do reset
    // ========================================================

    always @(posedge dut.sys_clk) begin

        if ((rst_n === 1'b1) &&
            (dut.pll_locked === 1'b1)) begin

            release_edges = release_edges + 1;

            #1 begin end

            case (release_edges)

                1, 2: begin

                    if (dut.sys_rst_n !== 1'b0)
                        $fatal(1,
                            "FAIL: reset liberado antes da 3a borda");

                end

                3: begin

                    if (dut.sys_rst_n !== 1'b1)
                        $fatal(1,
                            "FAIL: reset nao liberado na 3a borda");

                    $display(
                        "[PASS] Reset liberado exatamente na 3a borda"
                    );

                end

                default: begin

                    if (dut.sys_rst_n !== 1'b1)
                        $fatal(1,
                            "FAIL: reset voltou a ser ativado");

                end

            endcase

        end

    end


    // ========================================================
    // Monitor: ativacao assincrona do reset
    // ========================================================

    always @(negedge dut.pll_locked or negedge rst_n) begin

        release_edges = 0;

        #1 begin end

        if (dut.sys_rst_n !== 1'b0)
            $fatal(1,
                "FAIL: reset nao ativado assincronamente");

    end


    // ========================================================
    // Sequencia principal
    // ========================================================

    initial begin

        rst_n = 1'b0;

        spi_sclk = 1'b0;
        spi_cs_n = 1'b1;
        spi_mosi = 1'b0;

        release_edges = 0;

        #5000 begin end

        $display("");
        $display("TESTE 1 - Reset global");

        if (dut.sys_rst_n !== 1'b0)
            $fatal(1, "FAIL: reset global");

        rst_n = 1'b1;

        repeat (10) @(posedge clk)
            if (dut.sys_rst_n !== 1'b0)
                $fatal(1, "FAIL: AES saiu do reset sem PLL");

        $display("[PASS] AES permanece em reset sem PLL");


        // ----------------------------------------------------
        // TESTE 2 - Habilitacao do PLL via SPI
        // ----------------------------------------------------

        $display("");
        $display("TESTE 2 - Habilitacao do PLL via SPI");

        // DIV_SEL = 00 (/1)
        // PLL_ENABLE = 1
        // MEM_SEL_AES = 0

        spi_write(
            ADDR_SYSTEM_CONTROL,
            32'h00000002
        );

        if (dut.pll_enable !== 1'b1)
            $fatal(1, "FAIL: PLL nao habilitado");

        wait (dut.pll_locked === 1'b1) begin end

        wait (dut.sys_rst_n === 1'b1) begin end

        if (release_edges < 3)
            $fatal(1, "FAIL: numero de bordas insuficiente");

        $display("[PASS] PLL adquiriu lock");
        $display("[PASS] AES saiu do reset");


        // ----------------------------------------------------
        // TESTE 3 - Leitura do status via SPI
        // ----------------------------------------------------

        $display("");
        $display("TESTE 3 - Leitura SYSTEM_STATUS");

        spi_read(ADDR_SYSTEM_STATUS, status);

        if (status[0] !== 1'b1)
            $fatal(1, "FAIL: leitura PLL_LOCKED via SPI");

        $display("[PASS] SYSTEM_STATUS indica PLL_LOCKED");


        // ----------------------------------------------------
        // TESTE 4 - Perda de lock
        // ----------------------------------------------------

        $display("");
        $display("TESTE 4 - Desabilitacao do PLL via SPI");

        spi_write(
            ADDR_SYSTEM_CONTROL,
            32'b0
        );

        wait (dut.pll_locked === 1'b0) begin end

        #1 begin end

        if (dut.sys_rst_n !== 1'b0)
            $fatal(1, "FAIL: reset nao ativado apos perda de lock");

        $display("[PASS] Perda de lock ativou reset");


        // ----------------------------------------------------
        // TESTE 5 - Reaquisicao do PLL
        // ----------------------------------------------------

        $display("");
        $display("TESTE 5 - Reaquisicao do PLL");

        spi_write(
            ADDR_SYSTEM_CONTROL,
            32'h00000002
        );

        wait (dut.pll_locked === 1'b1) begin end

        wait (dut.sys_rst_n === 1'b1) begin end

        if (release_edges < 3)
            $fatal(1, "FAIL: reaquisicao sem sincronizacao");

        $display("[PASS] PLL readquiriu lock");
        $display("[PASS] Reset liberado novamente");


        // ----------------------------------------------------
        // TESTE 6 - Reset global durante funcionamento
        // ----------------------------------------------------

        $display("");
        $display("TESTE 6 - Reset global durante funcionamento");

        rst_n = 1'b0;

        #1 begin end

        if (dut.sys_rst_n !== 1'b0)
            $fatal(1, "FAIL: reset global nao ativado");

        $display("[PASS] Reset global ativado assincronamente");


        // ----------------------------------------------------
        // Resultado final
        // ----------------------------------------------------

        $display("");
        $display("========================================");
        $display("MINISOC TOP RESET: TODOS OS TESTES PASSARAM");
        $display("========================================");

        $finish;

    end


    // ========================================================
    // Timeout global
    // ========================================================

    initial begin

        #500000000 begin end

        $fatal(1, "FAIL: timeout global");

    end

endmodule
