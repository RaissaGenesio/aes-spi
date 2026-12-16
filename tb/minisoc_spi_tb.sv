`timescale 1ns/1ps

module minisoc_spi_tb;

    logic         clk_i;
    logic         rst_n_i;

    logic         spi_sclk_i;
    logic         spi_cs_n_i;
    logic         spi_mosi_i;
    logic         spi_miso_o;

    logic [127:0] cfg_key_o;
    logic [127:0] cfg_iv_o;
    logic [63:0]  cfg_counter_o;
    logic [8:0]   cfg_num_blocks_o;
    logic [2:0]   cfg_mode_o;
    logic         cfg_decrypt_o;
    logic         aes_start_o;

    logic         aes_busy_i;
    logic         aes_done_i;
    logic         aes_error_i;
    logic [8:0]   aes_blocks_done_i;

    logic         mem_sel_aes_o;
    logic         pll_enable_o;
    logic [1:0]   pll_div_sel_o;

    logic         pll_locked_i;
    logic         cdc_ready_i;

    logic         start_seen;
    integer start_cycles;

    localparam logic [5:0] ADDR_KEY0           = 6'h00;
    localparam logic [5:0] ADDR_NUM_BLOCKS     = 6'h0A;
    localparam logic [5:0] ADDR_AES_CONTROL    = 6'h0B;
    localparam logic [5:0] ADDR_AES_STATUS     = 6'h0C;
    localparam logic [5:0] ADDR_SYSTEM_CONTROL = 6'h0E;
    localparam logic [5:0] ADDR_SYSTEM_STATUS  = 6'h0F;
    localparam logic [5:0] ADDR_NOP            = 6'h3F;


    // ============================================================
    // DUT
    // ============================================================

    minisoc_spi dut (
        .clk_i               (clk_i),
        .rst_n_i             (rst_n_i),

        .spi_sclk_i          (spi_sclk_i),
        .spi_cs_n_i          (spi_cs_n_i),
        .spi_mosi_i          (spi_mosi_i),
        .spi_miso_o          (spi_miso_o),

        .cfg_key_o           (cfg_key_o),
        .cfg_iv_o            (cfg_iv_o),
        .cfg_counter_o       (cfg_counter_o),
        .cfg_num_blocks_o    (cfg_num_blocks_o),
        .cfg_mode_o          (cfg_mode_o),
        .cfg_decrypt_o       (cfg_decrypt_o),
        .aes_start_o         (aes_start_o),

        .aes_busy_i          (aes_busy_i),
        .aes_done_i          (aes_done_i),
        .aes_error_i         (aes_error_i),
        .aes_blocks_done_i   (aes_blocks_done_i),

        .mem_sel_aes_o       (mem_sel_aes_o),
        .pll_enable_o        (pll_enable_o),
        .pll_div_sel_o       (pll_div_sel_o),

        .pll_locked_i        (pll_locked_i),
        .cdc_ready_i         (cdc_ready_i)
    );


    // ============================================================
    // Clock always-on: 2 GHz
    // Periodo = 0.5 ns
    // ============================================================

    initial begin
        clk_i = 1'b0;

        forever begin
            #0.25 clk_i = ~clk_i;
        end
    end


    // ============================================================
    // Monitor do START
    // ============================================================

        always_ff @(posedge clk_i or negedge rst_n_i) begin

        if (!rst_n_i) begin
            start_seen   <= 1'b0;
            start_cycles <= 0;
        end
        else if (aes_start_o) begin
            start_seen   <= 1'b1;
            start_cycles <= start_cycles + 1;
        end

    end


    // ============================================================
    // Transacao SPI de 40 bits
    // SPI Mode 0 / MSB-first / 25 MHz
    // ============================================================

    task automatic spi_transfer_40 (
        input  logic [39:0] tx_frame,
        output logic [39:0] rx_frame
    );

        integer i;

        begin

            rx_frame = 40'b0;

            spi_sclk_i = 1'b0;
            spi_cs_n_i = 1'b0;

            #20 begin end

            for (i = 39; i >= 0; i = i - 1) begin

                // MOSI fica valido antes da borda de subida.
                spi_mosi_i = tx_frame[i];

                #10 begin end

                // Borda de subida:
                // DUT amostra MOSI e mestre amostra MISO.
                spi_sclk_i = 1'b1;

                #1 begin end
                rx_frame[i] = spi_miso_o;

                #9 begin end

                // Borda de descida:
                // DUT atualiza MISO.
                spi_sclk_i = 1'b0;

                #20 begin end
            end

            spi_cs_n_i = 1'b1;
            spi_mosi_i = 1'b0;

            #100 begin end
        end
    endtask


    // ============================================================
    // Escrita SPI
    // ============================================================

    task automatic spi_write (
        input logic [5:0]  addr,
        input logic [31:0] data
    );

        logic [39:0] tx;
        logic [39:0] rx;

        begin

            tx = {
                1'b0,      // WRITE
                addr,
                1'b0,      // RSV
                data
            };

            spi_transfer_40(tx, rx);

        end
    endtask


    // ============================================================
    // Leitura SPI
    //
    // 1a transacao: READ request
    // 2a transacao: NOP 0x3F
    // ============================================================

    task automatic spi_read (
        input  logic [5:0]  addr,
        output logic [31:0] data
    );

        logic [39:0] tx;
        logic [39:0] rx;

        begin

            // --------------------------------------------
            // Primeira transacao: solicita leitura
            // --------------------------------------------

            tx = {
                1'b1,          // READ
                addr,
                1'b0,          // RSV
                32'b0
            };

            spi_transfer_40(tx, rx);


            // --------------------------------------------
            // Segunda transacao: NOP para retorno
            // --------------------------------------------

            tx = {
                1'b0,
                ADDR_NOP,
                1'b0,
                32'b0
            };

            spi_transfer_40(tx, rx);

            data = rx[31:0];

        end
    endtask


    // ============================================================
    // Testes
    // ============================================================

    logic [31:0] read_value;

    initial begin

        // Valores iniciais
        rst_n_i            = 1'b0;

        spi_sclk_i         = 1'b0;
        spi_cs_n_i         = 1'b1;
        spi_mosi_i         = 1'b0;

        aes_busy_i         = 1'b0;
        aes_done_i         = 1'b0;
        aes_error_i        = 1'b0;
        aes_blocks_done_i  = 9'd0;

        pll_locked_i       = 1'b0;
        cdc_ready_i         = 1'b1;

        #10 begin end

        rst_n_i = 1'b1;

        #20 begin end


        // ========================================================
        // TESTE 1 - Escrita KEY0
        // ========================================================

        $display("");
        $display("TESTE 1 - Escrita KEY0");

        spi_write(
            ADDR_KEY0,
            32'h11223344
        );

        if (cfg_key_o[127:96] !== 32'h11223344) begin
            $fatal(
                1,
                "FAIL KEY0: esperado=11223344 obtido=%08h",
                cfg_key_o[127:96]
            );
        end

        $display(
            "PASS KEY0 = %08h",
            cfg_key_o[127:96]
        );


        // ========================================================
        // TESTE 2 - NUM_BLOCKS = 256
        // ========================================================

        $display("");
        $display("TESTE 2 - NUM_BLOCKS");

        spi_write(
            ADDR_NUM_BLOCKS,
            32'd256
        );

        if (cfg_num_blocks_o !== 9'd256) begin
            $fatal(
                1,
                "FAIL NUM_BLOCKS: esperado=256 obtido=%0d",
                cfg_num_blocks_o
            );
        end

        $display(
            "PASS NUM_BLOCKS = %0d",
            cfg_num_blocks_o
        );


        // ========================================================
        // TESTE 3 - AES_CONTROL
        //
        // MODE    = 3'b001
        // DECRYPT = 1
        // START   = 1
        // ========================================================

        $display("");
        $display("TESTE 3 - AES_CONTROL");


        spi_write(
            ADDR_AES_CONTROL,
            32'h00000007
        );

        if (cfg_mode_o !== 3'b001) begin
            $fatal(
                1,
                "FAIL MODE: esperado=001 obtido=%03b",
                cfg_mode_o
            );
        end

        if (cfg_decrypt_o !== 1'b1) begin
            $fatal(
                1,
                "FAIL DECRYPT"
            );
        end

        if (!start_seen) begin
            $fatal(
                1,
                "FAIL START: pulso nao detectado"
            );
        end

        $display(
            "PASS AES_CONTROL MODE=%03b DECRYPT=%b START detectado",
            cfg_mode_o,
            cfg_decrypt_o
        );


        // ========================================================
        // TESTE 4 - SYSTEM_CONTROL
        //
        // MEM_SEL_AES = 1
        // PLL_ENABLE  = 1
        // PLL_DIV_SEL = 2'b10
        // ========================================================

        $display("");
        $display("TESTE 4 - SYSTEM_CONTROL");

        spi_write(
            ADDR_SYSTEM_CONTROL,
            32'h0000000B
        );

        if (mem_sel_aes_o !== 1'b1 ||
            pll_enable_o  !== 1'b1 ||
            pll_div_sel_o !== 2'b10) begin

            $fatal(
                1,
                "FAIL SYSTEM_CONTROL"
            );
        end

        $display(
            "PASS SYSTEM_CONTROL MEM=%b PLL_EN=%b DIV=%02b",
            mem_sel_aes_o,
            pll_enable_o,
            pll_div_sel_o
        );


        // ========================================================
        // TESTE 5 - Leitura KEY0
        // ========================================================

        $display("");
        $display("TESTE 5 - Leitura KEY0");

        spi_read(
            ADDR_KEY0,
            read_value
        );

        if (read_value !== 32'h11223344) begin
            $fatal(
                1,
                "FAIL READ KEY0: esperado=11223344 obtido=%08h",
                read_value
            );
        end

        $display(
            "PASS READ KEY0 = %08h",
            read_value
        );


        // ========================================================
        // TESTE 6 - AES_STATUS
        // ========================================================

        $display("");
        $display("TESTE 6 - AES_STATUS");

        aes_busy_i        = 1'b1;
        aes_done_i        = 1'b1;
        aes_error_i       = 1'b0;
        aes_blocks_done_i = 9'd5;

        spi_read(
            ADDR_AES_STATUS,
            read_value
        );

        if (read_value[0] !== 1'b1 ||
            read_value[1] !== 1'b1 ||
            read_value[2] !== 1'b0 ||
            read_value[11:3] !== 9'd5) begin

            $fatal(
                1,
                "FAIL AES_STATUS: obtido=%08h",
                read_value
            );
        end

        $display(
            "PASS AES_STATUS = %08h",
            read_value
        );


        // ========================================================
        // TESTE 7 - SYSTEM_STATUS / PLL_LOCKED
        // ========================================================

        $display("");
        $display("TESTE 7 - SYSTEM_STATUS");

        pll_locked_i = 1'b1;

        spi_read(
            ADDR_SYSTEM_STATUS,
            read_value
        );

        if (read_value[2:0] !== 3'b011) begin
            $fatal(
                1,
                "FAIL SYSTEM_STATUS inicial: esperado=011 obtido=%03b",
                read_value[2:0]
            );
        end

        $display(
            "PASS SYSTEM_STATUS = %08h",
            read_value
        );


        // ========================================================
                // ========================================================
        // TESTE 8 - Escrita dos registradores restantes
        // ========================================================

        $display("");
        $display("TESTE 8 - Escrita dos registradores restantes");

        // KEY1, KEY2 e KEY3
        spi_write(6'h01, 32'h55667788);
        spi_write(6'h02, 32'h99AABBCC);
        spi_write(6'h03, 32'hDDEEFF00);

        if (cfg_key_o !== 128'h112233445566778899AABBCCDDEEFF00)
            $fatal(1, "FAIL KEY: obtido=%032h", cfg_key_o);

        $display("PASS KEY = %032h", cfg_key_o);


        // IV0, IV1, IV2 e IV3
        spi_write(6'h04, 32'h00112233);
        spi_write(6'h05, 32'h44556677);
        spi_write(6'h06, 32'h8899AABB);
        spi_write(6'h07, 32'hCCDDEEFF);

        if (cfg_iv_o !== 128'h00112233445566778899AABBCCDDEEFF)
            $fatal(1, "FAIL IV: obtido=%032h", cfg_iv_o);

        $display("PASS IV = %032h", cfg_iv_o);


        // COUNTER_HI e COUNTER_LO
        spi_write(6'h08, 32'h12345678);
        spi_write(6'h09, 32'h9ABCDEF0);

        if (cfg_counter_o !== 64'h123456789ABCDEF0)
            $fatal(1, "FAIL COUNTER: obtido=%016h", cfg_counter_o);

        $display("PASS COUNTER = %016h", cfg_counter_o);


        // ========================================================
        // TESTE 9 - Leitura de todos os registradores R/W
        // ========================================================

        $display("");
        $display("TESTE 9 - Leitura dos registradores R/W");

        begin : check_rw_registers

            logic [31:0] expected [0:14];
            integer i;

            expected[0]  = 32'h11223344;
            expected[1]  = 32'h55667788;
            expected[2]  = 32'h99AABBCC;
            expected[3]  = 32'hDDEEFF00;

            expected[4]  = 32'h00112233;
            expected[5]  = 32'h44556677;
            expected[6]  = 32'h8899AABB;
            expected[7]  = 32'hCCDDEEFF;

            expected[8]  = 32'h12345678;
            expected[9]  = 32'h9ABCDEF0;

            expected[10] = 32'h00000100;
            expected[11] = 32'h00000006;

            expected[12] = 32'h0000002B;

            expected[14] = 32'h0000000B;

            for (i = 0; i <= 14; i = i + 1) begin

                // VERSION sera verificado separadamente.
                if (i != 13) begin

                    spi_read(i[5:0], read_value);

                    if (read_value !== expected[i])
                        $fatal(1,
                            "FAIL READ ADDR=%02h EXP=%08h GOT=%08h",
                            i[5:0],
                            expected[i],
                            read_value
                        );

                    $display(
                        "PASS READ ADDR=%02h DATA=%08h",
                        i[5:0],
                        read_value
                    );
                end
            end
        end


        // ========================================================
        // TESTE 10 - Registradores somente leitura
        // ========================================================

        $display("");
        $display("TESTE 10 - Protecao dos registradores R");

        begin : check_read_only

            logic [31:0] version_before;
            logic [31:0] system_status_before;

            // AES_STATUS
            spi_write(6'h0C, 32'hFFFFFFFF);
            spi_read(6'h0C, read_value);

            if (read_value !== 32'h0000002B)
                $fatal(1, "FAIL: AES_STATUS alterado por WRITE");

            $display("PASS AES_STATUS protegido");


            // VERSION
            spi_read(6'h0D, version_before);

            if ($isunknown(version_before))
                $fatal(1, "FAIL: VERSION indefinido");

            spi_write(6'h0D, ~version_before);
            spi_read(6'h0D, read_value);

            if (read_value !== version_before)
                $fatal(1, "FAIL: VERSION alterado por WRITE");

            $display("PASS VERSION protegido");


            // SYSTEM_STATUS
            spi_read(6'h0F, system_status_before);

            spi_write(6'h0F, 32'hFFFFFFFF);
            spi_read(6'h0F, read_value);

            if (read_value !== system_status_before)
                $fatal(1,
                    "FAIL: SYSTEM_STATUS alterado por WRITE. EXP=%08h GOT=%08h",
                    system_status_before,
                    read_value
                );

            $display("PASS SYSTEM_STATUS protegido");

        end
        // ========================================================
        // TESTE 11 - Transacao SPI interrompida
        // ========================================================

        $display("");
        $display("TESTE 11 - Transacao SPI interrompida");

        begin : check_aborted_frame

            logic [39:0] tx;
            integer i;

            tx = {
                1'b0,
                ADDR_KEY0,
                1'b0,
                32'hDEADBEEF
            };

            spi_sclk_i = 1'b0;
            spi_cs_n_i = 1'b0;

            #20 begin end

            // Envia somente 39 dos 40 bits.
            for (i = 39; i >= 1; i = i - 1) begin

                spi_mosi_i = tx[i];

                #10 begin end
                spi_sclk_i = 1'b1;

                #10 begin end
                spi_sclk_i = 1'b0;

                #20 begin end

            end

            // Interrompe a transacao antes do ultimo bit.
            spi_cs_n_i = 1'b1;
            spi_mosi_i = 1'b0;

            #100 begin end

            if (cfg_key_o[127:96] !== 32'h11223344)
                $fatal(1, "FAIL: frame incompleto alterou KEY0");

            // Verifica recuperacao apos a interrupcao.
            spi_write(ADDR_KEY0, 32'hA5A55A5A);
            spi_read(ADDR_KEY0, read_value);

            if (read_value !== 32'hA5A55A5A)
                $fatal(1, "FAIL: SPI nao recuperou apos aborto");

            // Restaura o valor original.
            spi_write(ADDR_KEY0, 32'h11223344);

            $display("PASS: frame incompleto descartado");
            $display("PASS: SPI recuperado apos aborto");

        end


        // ========================================================
        // TESTE 12 - Frame com RSV invalido
        // ========================================================

        $display("");
        $display("TESTE 12 - RSV invalido");

        begin : check_reserved_bit

            logic [39:0] rx;

            spi_transfer_40(
                {
                    1'b0,
                    ADDR_KEY0,
                    1'b1,
                    32'hFFFFFFFF
                },
                rx
            );

            spi_read(ADDR_KEY0, read_value);

            if (read_value !== 32'h11223344)
                $fatal(1, "FAIL: escrita com RSV=1 aceita");

            $display("PASS: escrita com RSV=1 ignorada");

        end


        // ========================================================
        // TESTE 13 - Duracao do pulso START
        // ========================================================

        $display("");
        $display("TESTE 13 - Duracao do START");

        begin : check_start_pulse

            integer cycles_before;

            cycles_before = start_cycles;

            // MODE=001, DECRYPT=1, START=0.
            spi_write(ADDR_AES_CONTROL, 32'h00000006);

            if (start_cycles !== cycles_before)
                $fatal(1, "FAIL: START acionado com bit 0");

            // MODE=001, DECRYPT=1, START=1.
            spi_write(ADDR_AES_CONTROL, 32'h00000007);

            if (start_cycles !== (cycles_before + 1))
                $fatal(1, "FAIL: START nao durou um ciclo");

            if (aes_start_o !== 1'b0)
                $fatal(1, "FAIL: START permaneceu ativo");

            // Novo comando START.
            spi_write(ADDR_AES_CONTROL, 32'h00000007);

            if (start_cycles !== (cycles_before + 2))
                $fatal(1, "FAIL: segundo START incorreto");

            if (aes_start_o !== 1'b0)
                $fatal(1, "FAIL: segundo START permaneceu ativo");

            $display("PASS: START=0 nao gera comando");
            $display("PASS: START dura um ciclo de clk_i");
            $display("PASS: comandos START consecutivos");

        end


        // ========================================================
        // TESTE 14 - NOP sem resposta pendente
        // ========================================================

        $display("");
        $display("TESTE 14 - NOP isolado");

        begin : check_isolated_nop

            logic [39:0] rx;

            // Executa uma leitura completa.
            spi_read(ADDR_KEY0, read_value);

            if (read_value !== 32'h11223344)
                $fatal(1, "FAIL: leitura anterior ao NOP");

            // Envia outro NOP sem novo READ request.
            spi_transfer_40(
                {
                    1'b0,
                    ADDR_NOP,
                    1'b0,
                    32'b0
                },
                rx
            );

            if (rx !== 40'b0)
                $fatal(1, "FAIL: NOP retornou resposta antiga");

            $display("PASS: NOP sem resposta pendente");

        end

        // ========================================================
        // TESTE 15 - NOP com R/W invalido
        // ========================================================

        $display("");
        $display("TESTE 15 - NOP com R/W invalido");

        begin : check_nop_rw

            logic [39:0] tx;
            logic [39:0] rx;

            // 1. Solicita leitura de KEY0.
            tx = {
                1'b1,
                ADDR_KEY0,
                1'b0,
                32'b0
            };

            spi_transfer_40(tx, rx);

            // 2. Envia NOP com R/W=1.
            // Esse frame nao deve ser aceito como retorno.
            tx = {
                1'b1,
                ADDR_NOP,
                1'b0,
                32'b0
            };

            spi_transfer_40(tx, rx);

            if (rx !== 40'b0)
                $fatal(1, "FAIL: NOP READ retornou dados");

            // 3. Envia NOP valido, com R/W=0.
            // A resposta anterior deve continuar pendente.
            tx = {
                1'b0,
                ADDR_NOP,
                1'b0,
                32'b0
            };

            spi_transfer_40(tx, rx);

            if (rx[31:0] !== 32'h11223344)
                $fatal(1, "FAIL: resposta anterior foi perdida");

            $display("PASS: NOP READ ignorado");
            $display("PASS: resposta preservada");
            $display("PASS: NOP WRITE retornou KEY0");

        end


	// RESULTADO
        // ========================================================


        // ========================================================
        // TESTE 16 - CDC_READY e rejeicao de START
        // ========================================================

        $display("");
        $display("TESTE 16 - CDC_READY / START_REJECTED");

        begin : check_cdc_ready

            integer cycles_before;

            // CDC indisponivel: START deve ser rejeitado.
            cdc_ready_i = 1'b0;
            cycles_before = start_cycles;

            spi_write(ADDR_AES_CONTROL, 32'h00000007);

            if (start_cycles !== cycles_before)
                $fatal(1, "FAIL: START aceito com CDC_READY=0");

            spi_read(ADDR_SYSTEM_STATUS, read_value);

            if (read_value[2:0] !== 3'b101)
                $fatal(1, "FAIL: SYSTEM_STATUS apos rejeicao: esperado=101 obtido=%03b", read_value[2:0]);

            $display("PASS: START rejeitado com CDC_READY=0");
            $display("PASS: START_REJECTED ativado");


            // Limpa somente o indicador de rejeicao.
            cycles_before = start_cycles;

            spi_write(ADDR_AES_CONTROL, 32'h00000020);

            if (start_cycles !== cycles_before)
                $fatal(1, "FAIL: limpeza acionou START");

            spi_read(ADDR_SYSTEM_STATUS, read_value);

            if (read_value[2:0] !== 3'b001)
                $fatal(1, "FAIL: indicador nao foi limpo: esperado=001 obtido=%03b", read_value[2:0]);

            $display("PASS: START_REJECTED limpo sem gerar START");


            // CDC disponivel: START deve ser aceito.
            cdc_ready_i = 1'b1;
            cycles_before = start_cycles;

            spi_write(ADDR_AES_CONTROL, 32'h00000007);

            if (start_cycles !== (cycles_before + 1))
                $fatal(1, "FAIL: START nao aceito com CDC_READY=1");

            spi_read(ADDR_SYSTEM_STATUS, read_value);

            if (read_value[2:0] !== 3'b011)
                $fatal(1, "FAIL: SYSTEM_STATUS apos recuperacao: esperado=011 obtido=%03b", read_value[2:0]);

            $display("PASS: START aceito com CDC_READY=1");
            $display("PASS: SYSTEM_STATUS validado");

        end


        $display("");
        $display("========================================");
        $display("PASS: front-end SPI validado.");
        $display("========================================");
        $display("");

        $finish;
    end

endmodule
