`timescale 1ns/1ps

module minisoc_aes_top_tb;

    logic clk = 1'b0;
    logic rst_n = 1'b0;

    always #0.25 clk = ~clk;

    // Configuracoes do AES Engine.
    logic start;
    logic [127:0] cfg_key;
    logic [127:0] cfg_iv;
    logic [8:0] cfg_num_blocks;
    logic [2:0] cfg_mode;
    logic cfg_decrypt;

    // Status.
    logic busy;
    logic done;
    logic error;
    logic [8:0] blocks_done;

    // Ownership.
    logic mem_sel_aes;

    // Interface externa.
    logic ext_clk;
    logic [9:0] ext_addr;
    logic [31:0] ext_wdata;
    logic ext_wr_en;
    logic [31:0] ext_rdata;

    // Interface AES.
    logic [9:0] aes_addr;
    logic [31:0] aes_wdata;
    logic aes_wr_en;
    logic [31:0] aes_rdata;

    int write_count = 0;

    // ========================================================
    // Vetores de referencia
    // ========================================================

    localparam logic [127:0] KEY_FIPS =
        128'h000102030405060708090a0b0c0d0e0f;

    localparam logic [127:0] PT_FIPS =
        128'h00112233445566778899aabbccddeeff;

    localparam logic [127:0] CT_FIPS =
        128'h69c4e0d86a7b0430d8cdb78070b4c55a;

    localparam logic [127:0] KEY_NIST =
        128'h2b7e151628aed2a6abf7158809cf4f3c;

    localparam logic [127:0] PT0 =
        128'h6bc1bee22e409f96e93d7e117393172a;

    localparam logic [127:0] PT1 =
        128'hae2d8a571e03ac9c9eb76fac45af8e51;

    localparam logic [127:0] CT0 =
        128'h3ad77bb40d7a3660a89ecaf32466ef97;

    localparam logic [127:0] CT1 =
        128'hf5d3d58503b9699de785895a96fdbaaf;

    // ========================================================
    localparam logic [127:0] IV_NIST =
        128'h000102030405060708090a0b0c0d0e0f;

    localparam logic [127:0] CBC_CT0 =
        128'h7649abac8119b246cee98e9b12e9197d;

    localparam logic [127:0] CBC_CT1 =
        128'h5086cb9b507219ee95db113a917678b2;

    // AES Engine
    // ========================================================
    logic [63:0] cfg_counter;

    localparam logic [63:0] CTR_COUNTER =
        64'h00000000ffffffff;

    localparam logic [127:0] CTR_CT0 =
        128'h272b8ac2592ae1928035b69e0f79948e;

    localparam logic [127:0] CTR_CT1 =
        128'ha6ebe63f286640fabdaf6a785236bc15;

    minisoc_aes_top dut (

        .clk_i            (clk),
        .rst_n_i          (rst_n),
        .start_i          (start),
        .cfg_key_i        (cfg_key),
        .cfg_iv_i         (cfg_iv),
        .cfg_counter_i (cfg_counter),
        .cfg_num_blocks_i (cfg_num_blocks),
        .cfg_mode_i       (cfg_mode),
        .cfg_decrypt_i    (cfg_decrypt),

        .busy_o           (busy),
        .done_o           (done),
        .error_o          (error),
        .blocks_done_o    (blocks_done),

        .mem_addr_o       (aes_addr),
        .mem_wdata_o      (aes_wdata),
        .mem_wr_en_o      (aes_wr_en),
        .mem_rdata_i      (aes_rdata)

    );

    // ========================================================
    // Memoria compartilhada
    // ========================================================

    // Interface entre o MUX e a memoria fisica.
    logic        mem_clk;
    logic [9:0]  mem_addr;
    logic [31:0] mem_wdata;
    logic        mem_wr_en;
    logic [31:0] mem_rdata;

    minisoc_mem_mux u_mem_mux (

        .mem_sel_aes_i (mem_sel_aes),

        .ext_clk_i     (ext_clk),
        .ext_addr_i    (ext_addr),
        .ext_wdata_i   (ext_wdata),
        .ext_wr_en_i   (ext_wr_en),
        .ext_rdata_o   (ext_rdata),

        .aes_clk_i     (clk),
        .aes_addr_i    (aes_addr),
        .aes_wdata_i   (aes_wdata),
        .aes_wr_en_i   (aes_wr_en),
        .aes_rdata_o   (aes_rdata),

        .mem_clk_o     (mem_clk),
        .mem_addr_o    (mem_addr),
        .mem_wdata_o   (mem_wdata),
        .mem_wr_en_o   (mem_wr_en),
        .mem_rdata_i   (mem_rdata)

    );

    minisoc_memory u_memory (

        .clk_i         (mem_clk),
        .addr_i        (mem_addr),
        .wdata_i       (mem_wdata),
        .wr_en_i       (mem_wr_en),
        .rdata_o       (mem_rdata)

    );

    // Conta as escritas realizadas pelo Engine.
    always @(posedge clk) begin

        if (rst_n && mem_sel_aes && aes_wr_en)
            write_count <= write_count + 1;

    end

    // ========================================================
    // Selecao segura de ownership no testbench
    // ========================================================

    task automatic select_owner(
        input logic owner
    );

        @(negedge clk);
        #0.01;

        mem_sel_aes = owner;

        #0.01;

    endtask

    // ========================================================
    // Escrita externa de uma palavra
    // ========================================================

    task automatic ext_write(
        input logic [9:0] addr,
        input logic [31:0] data
    );

        ext_addr   = addr;
        ext_wdata  = data;
        ext_wr_en  = 1'b1;

        #2.5;
        ext_clk = 1'b1;

        #2.5;
        ext_clk = 1'b0;
        ext_wr_en = 1'b0;

    endtask

    // ========================================================
    // Leitura externa de uma palavra
    // ========================================================

    task automatic ext_read(
        input logic [9:0] addr,
        input logic [31:0] expected
    );

        ext_addr  = addr;
        ext_wr_en = 1'b0;

        #2.5;
        ext_clk = 1'b1;

        #2.5;

        if (ext_rdata !== expected)
            $fatal(1,
                "FAIL: addr=%0d esperado=%h obtido=%h",
                addr, expected, ext_rdata);

        ext_clk = 1'b0;

    endtask

    // ========================================================
    // Escrita de um bloco de 128 bits
    // ========================================================

    task automatic write_block(
        input logic [9:0] base,
        input logic [127:0] data
    );

        ext_write(base,         data[127:96]);
        ext_write(base + 10'd1, data[95:64]);
        ext_write(base + 10'd2, data[63:32]);
        ext_write(base + 10'd3, data[31:0]);

    endtask

    // ========================================================
    // Verificacao de um bloco de 128 bits
    // ========================================================

    task automatic check_block(
        input logic [9:0] base,
        input logic [127:0] expected
    );

        ext_read(base,         expected[127:96]);
        ext_read(base + 10'd1, expected[95:64]);
        ext_read(base + 10'd2, expected[63:32]);
        ext_read(base + 10'd3, expected[31:0]);

    endtask

    // ========================================================
    // Executa uma operacao AES
    // ========================================================

    // Vetores do modelo de referencia.
    logic [127:0] ref_pt  [0:255];
    logic [127:0] ref_ecb [0:255];
    logic [127:0] ref_cbc [0:255];
    logic [127:0] ref_ctr [0:255];

    task automatic run_aes(
        input logic [127:0] key,
        input logic [8:0] num_blocks,
        input logic decrypt,
        input logic [2:0] mode,
        input logic expect_error,
        input logic [127:0] iv = 128'b0,
        input logic [63:0] counter = 64'b0
    );

        int initial_writes;

        select_owner(1'b1);

        initial_writes = write_count;

        @(negedge clk);

        cfg_key        = key;
        cfg_iv         = iv;
        cfg_counter    = counter;
        cfg_num_blocks = num_blocks;
        cfg_decrypt    = decrypt;
        cfg_mode       = mode;

        start = 1'b1;

        @(negedge clk);
        start = 1'b0;

        if (!expect_error && (busy !== 1'b1))
            $fatal(1, "FAIL: BUSY nao ativado");

        if (!expect_error && (done !== 1'b0))
            $fatal(1, "FAIL: DONE nao foi limpo");

        wait (done === 1'b1);

        #0.01;

        if (error !== expect_error)
            $fatal(1, "FAIL: status ERROR incorreto");

        if (busy !== 1'b0)
            $fatal(1, "FAIL: BUSY apos conclusao");

        if (expect_error) begin

            if (blocks_done !== 9'd0)
                $fatal(1, "FAIL: blocos processados com erro");

            if (write_count != initial_writes)
                $fatal(1, "FAIL: escrita com config invalida");

        end
        else begin

            if (blocks_done !== num_blocks)
                $fatal(1, "FAIL: BLOCKS_DONE incorreto");

            if ((write_count - initial_writes) !=
                (4 * int'(num_blocks)))
                $fatal(1, "FAIL: quantidade de escritas incorreta");

        end

        // Verifica DONE sticky.
        repeat (3) @(negedge clk);

        if (done !== 1'b1)
            $fatal(1, "FAIL: DONE nao permaneceu ativo");

        select_owner(1'b0);

    endtask

    // ========================================================
    // Regressao contra o modelo de referencia.
    // Verifica configuracoes invalidas e preservacao da memoria.
    task automatic run_invalid_reference_test(
        input logic [2:0] mode,
        input logic [8:0] num_blocks
    );

        run_aes(KEY_NIST, num_blocks, 1'b0,
                mode, 1'b1, IV_NIST, CTR_COUNTER);

        for (int i = 0; i < 256; i++) begin

            check_block({i[7:0], 2'b00}, ref_pt[i]);

        end

        $display(
            "PASS INVALID: mode=%03b blocks=%0d",
            mode, num_blocks
        );

    endtask

    task automatic run_reference_test(
        input logic [2:0] mode,
        input logic decrypt,
        input logic [8:0] num_blocks
    );

        logic [127:0] ciphertext;
        logic [9:0] base_addr;

        $display(
            "REF: mode=%03b decrypt=%0d blocks=%0d",
            mode, decrypt, num_blocks
        );

        // Carrega os dados de entrada.
        for (int i = 0; i < int'(num_blocks); i++) begin

            base_addr = {i[7:0], 2'b00};

            case (mode)
                3'b000: ciphertext = ref_ecb[i];
                3'b001: ciphertext = ref_cbc[i];
                3'b101: ciphertext = ref_ctr[i];
                default: $fatal(1, "Modo invalido na referencia");
            endcase

            if (decrypt)
                write_block(base_addr, ciphertext);
            else
                write_block(base_addr, ref_pt[i]);

        end

        // Executa o AES Engine.
        run_aes(KEY_NIST, num_blocks, decrypt,
                mode, 1'b0, IV_NIST, CTR_COUNTER);

        // Compara todos os resultados.
        for (int i = 0; i < int'(num_blocks); i++) begin

            base_addr = {i[7:0], 2'b00};

            case (mode)
                3'b000: ciphertext = ref_ecb[i];
                3'b001: ciphertext = ref_cbc[i];
                3'b101: ciphertext = ref_ctr[i];
                default: $fatal(1, "Modo invalido na referencia");
            endcase

            if (decrypt)
                check_block(base_addr, ref_pt[i]);
            else
                check_block(base_addr, ciphertext);

        end

        $display(
            "PASS REF: mode=%03b decrypt=%0d blocks=%0d",
            mode, decrypt, num_blocks
        );

    endtask

    // Testes dirigidos
    // ========================================================

    initial begin

        start          = 1'b0;
        cfg_key        = 128'b0;
        cfg_iv         = 128'b0;
        cfg_counter    = 64'b0;
        cfg_num_blocks = 9'b0;
        cfg_mode       = 3'b0;
        cfg_decrypt    = 1'b0;

        mem_sel_aes = 1'b0;

        ext_clk   = 1'b0;
        ext_addr  = 10'b0;
        ext_wdata = 0;
        ext_wr_en = 1'b0;

        #5;
        @(negedge clk);
        rst_n = 1'b1;

        // ----------------------------------------------------
        // TESTE 1: Encrypt - um bloco
        // ----------------------------------------------------

        $display("TESTE 1 - ECB encrypt FIPS-197");

        write_block(10'd0, PT_FIPS);

        run_aes(KEY_FIPS, 9'd1, 1'b0, 3'b000, 1'b0);

        check_block(10'd0, CT_FIPS);

        $display("PASS: encrypt de um bloco");

        // ----------------------------------------------------
        // TESTE 2: Decrypt - um bloco
        // ----------------------------------------------------

        $display("TESTE 2 - ECB decrypt FIPS-197");

        run_aes(KEY_FIPS, 9'd1, 1'b1, 3'b000, 1'b0);

        check_block(10'd0, PT_FIPS);

        $display("PASS: decrypt de um bloco");

        // ----------------------------------------------------
        // TESTE 3: Encrypt - dois blocos
        // ----------------------------------------------------

        $display("TESTE 3 - ECB encrypt dois blocos");

        write_block(10'd0, PT0);
        write_block(10'd4, PT1);

        run_aes(KEY_NIST, 9'd2, 1'b0, 3'b000, 1'b0);

        check_block(10'd0, CT0);
        check_block(10'd4, CT1);

        $display("PASS: encrypt de dois blocos");

        // ----------------------------------------------------
        // TESTE 4: Decrypt - dois blocos
        // ----------------------------------------------------

        $display("TESTE 4 - ECB decrypt dois blocos");

        run_aes(KEY_NIST, 9'd2, 1'b1, 3'b000, 1'b0);

        check_block(10'd0, PT0);
        check_block(10'd4, PT1);

        $display("PASS: decrypt de dois blocos");

        // ----------------------------------------------------
        // TESTE 5: NUM_BLOCKS = 0
        // ----------------------------------------------------

        $display("TESTE 5 - NUM_BLOCKS igual a zero");

        run_aes(KEY_FIPS, 9'd0, 1'b0, 3'b000, 1'b1);

        $display("PASS: numero de blocos invalido");

        // ----------------------------------------------------
        // TESTE 6: NUM_BLOCKS = 257
        // ----------------------------------------------------

        $display("TESTE 6 - NUM_BLOCKS acima de 256");

        run_aes(KEY_FIPS, 9'd257, 1'b0, 3'b000, 1'b1);

        $display("PASS: limite de blocos respeitado");

        // ----------------------------------------------------
        // TESTE 7: MODE reservado
        // ----------------------------------------------------

        $display("TESTE 7 - MODE invalido");

        run_aes(KEY_FIPS, 9'd1, 1'b0, 3'b111, 1'b1);

        check_block(10'd0, PT0);
        check_block(10'd4, PT1);

        $display("PASS: modo invalido e memoria preservada");

        $display("========================================");
        $display("PASS: AES Engine ECB validado.");

        $display("TESTE 8 - CBC encrypt um bloco");

        write_block(10'd0, PT0);
        run_aes(KEY_NIST, 9'd1, 1'b0,
                3'b001, 1'b0, IV_NIST);
        check_block(10'd0, CBC_CT0);

        $display("PASS: CBC encrypt um bloco");

        $display("TESTE 9 - CBC decrypt um bloco");

        write_block(10'd0, CBC_CT0);
        run_aes(KEY_NIST, 9'd1, 1'b1,
                3'b001, 1'b0, IV_NIST);
        check_block(10'd0, PT0);

        $display("PASS: CBC decrypt um bloco");

        $display("TESTE 10 - CBC encrypt dois blocos");

        write_block(10'd0, PT0);
        write_block(10'd4, PT1);

        run_aes(KEY_NIST, 9'd2, 1'b0,
                3'b001, 1'b0, IV_NIST);

        check_block(10'd0, CBC_CT0);
        check_block(10'd4, CBC_CT1);

        $display("PASS: CBC encrypt dois blocos");

        $display("TESTE 11 - CBC decrypt dois blocos");

        write_block(10'd0, CBC_CT0);
        write_block(10'd4, CBC_CT1);

        run_aes(KEY_NIST, 9'd2, 1'b1,
                3'b001, 1'b0, IV_NIST);

        check_block(10'd0, PT0);
        check_block(10'd4, PT1);

        $display("PASS: CBC decrypt dois blocos");

        $display("========================================");
        $display("PASS: AES Engine ECB e CBC validados.");
        $display("========================================");

        // TESTE 12: CTR encrypt - um bloco.

        $display("TESTE 12 - CTR encrypt um bloco");

        write_block(10'd0, PT0);

        run_aes(KEY_NIST, 9'd1, 1'b0,
                3'b101, 1'b0, IV_NIST, CTR_COUNTER);

        check_block(10'd0, CTR_CT0);

        $display("PASS: CTR encrypt um bloco");

        // TESTE 13: CTR decrypt - um bloco.

        $display("TESTE 13 - CTR decrypt um bloco");

        write_block(10'd0, CTR_CT0);

        run_aes(KEY_NIST, 9'd1, 1'b1,
                3'b101, 1'b0, IV_NIST, CTR_COUNTER);

        check_block(10'd0, PT0);

        $display("PASS: CTR decrypt um bloco");

        // TESTE 14: CTR encrypt - dois blocos.

        $display("TESTE 14 - CTR encrypt dois blocos");

        write_block(10'd0, PT0);
        write_block(10'd4, PT1);

        run_aes(KEY_NIST, 9'd2, 1'b0,
                3'b101, 1'b0, IV_NIST, CTR_COUNTER);

        check_block(10'd0, CTR_CT0);
        check_block(10'd4, CTR_CT1);

        $display("PASS: CTR encrypt dois blocos");

        // TESTE 15: CTR decrypt - dois blocos.

        $display("TESTE 15 - CTR decrypt dois blocos");

        write_block(10'd0, CTR_CT0);
        write_block(10'd4, CTR_CT1);

        run_aes(KEY_NIST, 9'd2, 1'b1,
                3'b101, 1'b0, IV_NIST, CTR_COUNTER);

        check_block(10'd0, PT0);
        check_block(10'd4, PT1);

        $display("PASS: CTR decrypt dois blocos");

        $display("========================================");
        $display("PASS: AES Engine ECB, CBC e CTR validados.");
        $display("========================================");

        // Carrega os vetores gerados pelo Python.
        $readmemh("tb/vectors/week6/plaintext.hex", ref_pt);
        $readmemh("tb/vectors/week6/ecb.hex", ref_ecb);
        $readmemh("tb/vectors/week6/cbc.hex", ref_cbc);
        $readmemh("tb/vectors/week6/ctr.hex", ref_ctr);

        // Verifica se os vetores foram carregados.
        for (int i = 0; i < 256; i++) begin

            if ($isunknown(ref_pt[i]) ||
                $isunknown(ref_ecb[i]) ||
                $isunknown(ref_cbc[i]) ||
                $isunknown(ref_ctr[i]))
                $fatal(1, "Vetor incompleto: bloco %0d", i);

        end

        // ECB: encrypt e decrypt.
        run_reference_test(3'b000, 1'b0, 9'd1);
        run_reference_test(3'b000, 1'b1, 9'd1);

        run_reference_test(3'b000, 1'b0, 9'd2);
        run_reference_test(3'b000, 1'b1, 9'd2);

        run_reference_test(3'b000, 1'b0, 9'd256);
        run_reference_test(3'b000, 1'b1, 9'd256);

        // CBC: encrypt e decrypt.
        run_reference_test(3'b001, 1'b0, 9'd1);
        run_reference_test(3'b001, 1'b1, 9'd1);

        run_reference_test(3'b001, 1'b0, 9'd2);
        run_reference_test(3'b001, 1'b1, 9'd2);

        run_reference_test(3'b001, 1'b0, 9'd256);
        run_reference_test(3'b001, 1'b1, 9'd256);

        // CTR: encrypt e decrypt.
        run_reference_test(3'b101, 1'b0, 9'd1);
        run_reference_test(3'b101, 1'b1, 9'd1);

        run_reference_test(3'b101, 1'b0, 9'd2);
        run_reference_test(3'b101, 1'b1, 9'd2);

        run_reference_test(3'b101, 1'b0, 9'd256);
        run_reference_test(3'b101, 1'b1, 9'd256);

        $display("========================================");
        $display("PASS: 18 testes do modelo de referencia.");
        $display("PASS: regressao ECB, CBC e CTR concluida.");
        $display("========================================");

        // Configuracoes invalidas adicionais.
        run_invalid_reference_test(3'b000, 9'd511);
        run_invalid_reference_test(3'b010, 9'd1);
        run_invalid_reference_test(3'b011, 9'd1);
        run_invalid_reference_test(3'b100, 9'd1);
        run_invalid_reference_test(3'b110, 9'd1);

        $display("========================================");
        $display("PASS: configuracoes invalidas adicionais.");
        $display("PASS: memoria integralmente preservada.");
        $display("========================================");

        $finish;

    end

    // Protecao contra simulacao infinita.
    initial begin

        #250000;
        $fatal(1, "FAIL: timeout global");

    end

endmodule
