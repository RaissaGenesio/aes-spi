`timescale 1ns/1ps

module minisoc_cdc_cmd_tb;

    // ========================================================
    // Clocks assincronos
    // ========================================================

    logic src_clk = 1'b0;
    logic dst_clk = 1'b0;

    always #5 src_clk = ~src_clk;
    always #7 dst_clk = ~dst_clk;


    // ========================================================
    // Reset e controle
    // ========================================================

    logic src_rst_n;
    logic dst_rst_n;

    logic src_start;
    logic dst_busy;

    integer start_count = 0;
    integer wait_counter = 0;
    integer timeout;


    // ========================================================
    // Configuracoes de entrada
    // ========================================================

    logic [127:0] src_key;
    logic [127:0] src_iv;
    logic [63:0]  src_counter;
    logic [8:0]   src_num_blocks;
    logic [2:0]   src_mode;
    logic         src_decrypt;


    // ========================================================
    // Configuracoes de saida
    // ========================================================

    logic [127:0] dst_key;
    logic [127:0] dst_iv;
    logic [63:0]  dst_counter;
    logic [8:0]   dst_num_blocks;
    logic [2:0]   dst_mode;
    logic         dst_decrypt;
    logic         src_ready_o;

    logic dst_start;


    // ========================================================
    // DUT
    // ========================================================

    minisoc_cdc_cmd dut (

        .src_clk_i        (src_clk),
        .src_rst_n_i      (src_rst_n),

        .src_start_i      (src_start),
        .src_key_i        (src_key),
        .src_iv_i         (src_iv),
        .src_counter_i    (src_counter),
        .src_num_blocks_i (src_num_blocks),
        .src_mode_i       (src_mode),
        .src_decrypt_i    (src_decrypt),

        .dst_clk_i        (dst_clk),
        .dst_rst_n_i      (dst_rst_n),

        .dst_busy_i       (dst_busy),

        .dst_start_o      (dst_start),
        .dst_key_o        (dst_key),
        .dst_iv_o         (dst_iv),
        .dst_counter_o    (dst_counter),
        .dst_num_blocks_o (dst_num_blocks),
        .dst_mode_o       (dst_mode),
        .dst_decrypt_o    (dst_decrypt),
        .src_ready_o      (src_ready_o)

    );


    // ========================================================
    // Monitor de START
    // ========================================================

    always @(posedge dst_clk) begin

        if (dst_rst_n && dst_start)
            start_count = start_count + 1;

    end


    // ========================================================
    // Aguarda disponibilidade do CDC
    // ========================================================

    task automatic wait_src_ready;

        integer timeout;

        begin

            timeout = 0;

            while ((src_ready_o !== 1'b1) &&
                   (timeout < 100)) begin

                @(posedge src_clk) timeout = timeout + 1;

            end

            if (src_ready_o !== 1'b1)
                $fatal(1, "FAIL: timeout aguardando SRC_READY");

        end

    endtask


    // ========================================================
    // Envia comando
    // ========================================================

    task automatic send_command(

        input logic [127:0] key,
        input logic [127:0] iv,
        input logic [63:0] counter,
        input logic [8:0] num_blocks,
        input logic [2:0] mode,
        input logic decrypt

    );

        begin

            wait_src_ready();

            @(negedge src_clk) begin

                src_key        = key;
                src_iv         = iv;
                src_counter    = counter;
                src_num_blocks = num_blocks;
                src_mode       = mode;
                src_decrypt    = decrypt;

                src_start = 1'b1;

            end

            @(negedge src_clk) src_start = 1'b0;

        end

    endtask


    // ========================================================
    // Aguarda START e verifica configuracoes
    // ========================================================

    task automatic check_launch(

        input logic [127:0] expected_key,
        input logic [127:0] expected_iv,
        input logic [63:0] expected_counter,
        input logic [8:0] expected_blocks,
        input logic [2:0] expected_mode,
        input logic expected_decrypt

    );

        integer timeout;

        begin

            timeout = 0;

            while ((dst_start !== 1'b1) &&
                   (timeout < 100)) begin

                @(negedge dst_clk) timeout = timeout + 1;

            end

            if (dst_start !== 1'b1)
                $fatal(1, "FAIL: START nao recebido");

            #1 begin

                if (dst_key !== expected_key)
                    $fatal(1, "FAIL: KEY incorreta");

                if (dst_iv !== expected_iv)
                    $fatal(1, "FAIL: IV incorreto");

                if (dst_counter !== expected_counter)
                    $fatal(1, "FAIL: COUNTER incorreto");

                if (dst_num_blocks !== expected_blocks)
                    $fatal(1, "FAIL: NUM_BLOCKS incorreto");

                if (dst_mode !== expected_mode)
                    $fatal(1, "FAIL: MODE incorreto");

                if (dst_decrypt !== expected_decrypt)
                    $fatal(1, "FAIL: DECRYPT incorreto");

            end

            @(posedge dst_clk) begin

                #1 if (dst_start !== 1'b0)
                    $fatal(1, "FAIL: START nao durou apenas um ciclo");

            end

            $display("[PASS] Configuracoes e START corretos");

        end

    endtask


    // ========================================================
    // Aguarda conclusao do handshake
    // ========================================================

    task automatic wait_ack;

        begin

            wait (src_ready_o === 1'b1)
                wait_counter = wait_counter + 1;

            repeat (2) @(posedge src_clk)
                wait_counter = wait_counter + 1;

        end

    endtask


    // ========================================================
    // Sequencia principal
    // ========================================================

    initial begin

        src_rst_n = 1'b0;
        dst_rst_n = 1'b0;

        src_start = 1'b0;
        dst_busy  = 1'b0;

        src_key        = '0;
        src_iv         = '0;
        src_counter    = '0;
        src_num_blocks = '0;
        src_mode       = '0;
        src_decrypt    = '0;

        repeat (5) @(posedge src_clk) wait_counter = wait_counter + 1;

        src_rst_n = 1'b1;
        dst_rst_n = 1'b1;

        wait_src_ready();


        // ====================================================
        // T01 - Transferencia completa
        // ====================================================

        $display("\nTESTE 1 - Transferencia de configuracao");

        send_command(

            128'h00112233445566778899aabbccddeeff,
            128'hffeeddccbbaa99887766554433221100,
            64'h0123456789abcdef,
            9'd256,
            3'd2,
            1'b1

        );

        check_launch(

            128'h00112233445566778899aabbccddeeff,
            128'hffeeddccbbaa99887766554433221100,
            64'h0123456789abcdef,
            9'd256,
            3'd2,
            1'b1

        );

        wait_ack();

        if (start_count != 1)
            $fatal(1, "FAIL: quantidade de START incorreta");

        $display("[PASS] T01");


        // ====================================================
        // T02 - Descarte durante BUSY
        // ====================================================

        $display("\nTESTE 2 - START durante BUSY");

        dst_busy = 1'b1;

        send_command(

            128'h11112222333344445555666677778888,
            128'h9999aaaabbbbccccddddeeeeffff0000,
            64'h1111222233334444,
            9'd10,
            3'd0,
            1'b0

        );

        wait_ack();

        repeat (5) @(posedge dst_clk) wait_counter = wait_counter + 1;

        #1 if (dst_start !== 1'b0)
            $fatal(1, "FAIL: START durante BUSY");

        if (start_count != 1)
            $fatal(1, "FAIL: comando ocupado nao foi descartado");

        dst_busy = 1'b0;

        $display("[PASS] T02 - Comando descartado");


        // ====================================================
        // T03 - Nova operacao apos BUSY
        // ====================================================

        $display("\nTESTE 3 - Nova operacao");

        send_command(

            128'haabbccddeeff00112233445566778899,
            128'h1234567890abcdef1234567890abcdef,
            64'hfedcba0987654321,
            9'd4,
            3'd1,
            1'b0

        );

        check_launch(

            128'haabbccddeeff00112233445566778899,
            128'h1234567890abcdef1234567890abcdef,
            64'hfedcba0987654321,
            9'd4,
            3'd1,
            1'b0

        );

        wait_ack();

        if (start_count != 2)
            $fatal(1, "FAIL: quantidade de START incorreta");

        $display("[PASS] T03");


        // ====================================================
        // T04 - Reset durante transferencia pendente
        // ====================================================

        $display("\nTESTE 4 - Perda de PLL durante transferencia");

        send_command(

            128'hdeadbeefdeadbeefdeadbeefdeadbeef,
            128'hcafebabecafebabecafebabecafebabe,
            64'h1111111122222222,
            9'd8,
            3'd2,
            1'b1

        );

        // Aguarda REQ chegar ao segundo estagio
        // do sincronizador, antes de ser consumida.
        wait (dut.req_sync_q[1] != dut.req_seen_q)
            wait_counter = wait_counter + 1;

        // Reinicializa o dominio de destino antes
        // da captura da requisicao sincronizada.
        @(negedge dst_clk) dst_rst_n = 1'b0;

        repeat (5) @(posedge src_clk) wait_counter = wait_counter + 1;

        if (dst_start !== 1'b0)
            $fatal(1, "FAIL: START durante reset");

        // Aguarda o dominio de origem perceber
        // que o destino perdeu disponibilidade.
        wait (dut.dst_ready_sync_q[1] === 1'b0)
            wait_counter = wait_counter + 1;

        repeat (3) @(negedge dst_clk) wait_counter = wait_counter + 1;

        dst_rst_n = 1'b1;

        wait_src_ready();

        repeat (5) @(posedge dst_clk) wait_counter = wait_counter + 1;

        #1 if (start_count != 2)
            $fatal(1, "FAIL: comando antigo reapareceu");

        $display("[PASS] T04 - Comando pendente invalidado");


        // ====================================================
        // T05 - Reset apos START emitido
        // ====================================================

        $display("\nTESTE 5 - Reset apos START emitido");

        send_command(

            128'hdead1234dead1234dead1234dead1234,
            128'hbeef5678beef5678beef5678beef5678,
            64'h123456789abcdef0,
            9'd12,
            3'd1,
            1'b0

        );

        // Aguarda o terceiro START valido.
        timeout = 0;

        while ((start_count < 3) && (timeout < 100)) begin
            @(negedge dst_clk) timeout = timeout + 1;
        end

        if (start_count != 3)
            $fatal(1, "FAIL: START nao foi emitido");

        // Reinicializa o dominio de destino.
        dst_rst_n = 1'b0;

        repeat (5) @(posedge src_clk) wait_counter = wait_counter + 1;

        wait (dut.dst_ready_sync_q[1] === 1'b0)
            wait_counter = wait_counter + 1;

        repeat (3) @(negedge dst_clk) wait_counter = wait_counter + 1;

        dst_rst_n = 1'b1;

        wait_src_ready();

        repeat (5) @(posedge dst_clk) wait_counter = wait_counter + 1;

        #1 if (start_count != 3)
            $fatal(1, "FAIL: comando executado novamente apos reset");

        $display("[PASS] T05 - Comando nao reapareceu apos reset");


        // ====================================================
        // T06 - Nova operacao apos recuperacao
        // ====================================================

        $display("\nTESTE 6 - Nova operacao apos recuperacao");

        send_command(

            128'h0123456789abcdef0123456789abcdef,
            128'hfedcba9876543210fedcba9876543210,
            64'h5555666677778888,
            9'd16,
            3'd0,
            1'b1

        );

        check_launch(

            128'h0123456789abcdef0123456789abcdef,
            128'hfedcba9876543210fedcba9876543210,
            64'h5555666677778888,
            9'd16,
            3'd0,
            1'b1

        );

        wait_ack();

        if (start_count != 4)
            $fatal(1, "FAIL: START apos recuperacao");

        $display("[PASS] T06");


        // ====================================================
        // Resultado
        // ====================================================

        $display("\n========================================");
        $display("CDC COMMAND: TODOS OS TESTES PASSARAM");
        $display("STARTS EMITIDOS: %0d", start_count);
        $display("========================================");

        $finish;

    end


    // ========================================================
    // Watchdog
    // ========================================================

    initial begin

        #200000 $fatal(1, "FAIL: watchdog do testbench");

    end

endmodule
