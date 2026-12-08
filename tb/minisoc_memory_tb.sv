`timescale 1ns/1ps

module minisoc_memory_tb;

    logic mem_sel_aes_i;

    logic ext_clk_i;
    logic [9:0] ext_addr_i;
    logic [31:0] ext_wdata_i;
    logic ext_wr_en_i;
    logic [31:0] ext_rdata_o;

    logic aes_clk_i;
    logic [9:0] aes_addr_i;
    logic [31:0] aes_wdata_i;
    logic aes_wr_en_i;
    logic [31:0] aes_rdata_o;

    logic [127:0] block_data;

    // ========================================================
    // DUT
    // ========================================================

    // Interface entre o MUX e a memoria fisica.
    logic        mem_clk;
    logic [9:0]  mem_addr;
    logic [31:0] mem_wdata;
    logic        mem_wr_en;
    logic [31:0] mem_rdata;

    minisoc_mem_mux u_mem_mux (

        .mem_sel_aes_i (mem_sel_aes_i),

        .ext_clk_i     (ext_clk_i),
        .ext_addr_i    (ext_addr_i),
        .ext_wdata_i   (ext_wdata_i),
        .ext_wr_en_i   (ext_wr_en_i),
        .ext_rdata_o   (ext_rdata_o),

        .aes_clk_i     (aes_clk_i),
        .aes_addr_i    (aes_addr_i),
        .aes_wdata_i   (aes_wdata_i),
        .aes_wr_en_i   (aes_wr_en_i),
        .aes_rdata_o   (aes_rdata_o),

        .mem_clk_o     (mem_clk),
        .mem_addr_o    (mem_addr),
        .mem_wdata_o   (mem_wdata),
        .mem_wr_en_o   (mem_wr_en),
        .mem_rdata_i   (mem_rdata)

    );

    minisoc_memory dut (

        .clk_i         (mem_clk),
        .addr_i        (mem_addr),
        .wdata_i       (mem_wdata),
        .wr_en_i       (mem_wr_en),
        .rdata_o       (mem_rdata)

    );

    // ========================================================
    // Escrita pela interface externa
    // ========================================================

    task automatic ext_write(
        input logic [9:0] addr,
        input logic [31:0] data
    );

        ext_addr_i  = addr;
        ext_wdata_i = data;
        ext_wr_en_i = 1'b1;

        #2.5;
        ext_clk_i = 1'b1;

        #2.5;
        ext_clk_i = 1'b0;

        ext_wr_en_i = 1'b0;

    endtask

    // ========================================================
    // Leitura pela interface externa
    // ========================================================

    task automatic ext_read(
        input logic [9:0] addr,
        input logic [31:0] expected
    );

        ext_addr_i  = addr;
        ext_wr_en_i = 1'b0;

        #2.5;
        ext_clk_i = 1'b1;

        #2.5;

        if (ext_rdata_o !== expected)
            $fatal(1,
                "FAIL EXT: addr=%0d esperado=%h obtido=%h",
                addr, expected, ext_rdata_o);

        ext_clk_i = 1'b0;

    endtask

    // ========================================================
    // Escrita pelo AES
    // ========================================================

    task automatic aes_write(
        input logic [9:0] addr,
        input logic [31:0] data
    );

        aes_addr_i  = addr;
        aes_wdata_i = data;
        aes_wr_en_i = 1'b1;

        #0.25;
        aes_clk_i = 1'b1;

        #0.25;
        aes_clk_i = 1'b0;

        aes_wr_en_i = 1'b0;

    endtask

    // ========================================================
    // Leitura pelo AES
    // ========================================================

    task automatic aes_read(
        input logic [9:0] addr,
        input logic [31:0] expected
    );

        aes_addr_i  = addr;
        aes_wr_en_i = 1'b0;

        #0.25;
        aes_clk_i = 1'b1;

        #0.25;

        if (aes_rdata_o !== expected)
            $fatal(1,
                "FAIL AES: addr=%0d esperado=%h obtido=%h",
                addr, expected, aes_rdata_o);

        aes_clk_i = 1'b0;

    endtask

    // ========================================================
    // Sequencia de testes
    // ========================================================

    initial begin

        mem_sel_aes_i = 1'b0;

        ext_clk_i   = 1'b0;
        ext_addr_i  = 10'b0;
        ext_wdata_i = 32'b0;
        ext_wr_en_i = 1'b0;

        aes_clk_i   = 1'b0;
        aes_addr_i  = 10'b0;
        aes_wdata_i = 32'b0;
        aes_wr_en_i = 1'b0;

        #10;

        $display("TESTE 1 - Escrita e leitura externa");

        ext_write(10'd100, 32'h12345678);
        ext_read (10'd100, 32'h12345678);

        $display("PASS: acesso externo");

        $display("TESTE 2 - Endereco minimo");

        ext_write(10'd0, 32'hAAAAAAAA);
        ext_read (10'd0, 32'hAAAAAAAA);

        $display("PASS: endereco 0");

        $display("TESTE 3 - Endereco maximo");

        ext_write(10'd1023, 32'hBBBBBBBB);
        ext_read (10'd1023, 32'hBBBBBBBB);

        $display("PASS: endereco 1023");

        $display("TESTE 4 - Bloco AES de 128 bits");

        block_data =
            128'h00112233445566778899AABBCCDDEEFF;

        ext_write(10'd0, block_data[127:96]);
        ext_write(10'd1, block_data[95:64]);
        ext_write(10'd2, block_data[63:32]);
        ext_write(10'd3, block_data[31:0]);

        ext_read(10'd0, 32'h00112233);
        ext_read(10'd1, 32'h44556677);
        ext_read(10'd2, 32'h8899AABB);
        ext_read(10'd3, 32'hCCDDEEFF);

        $display("PASS: bloco AES armazenado");

        $display("TESTE 5 - Ownership para AES");

        #1;
        mem_sel_aes_i = 1'b1;
        #1;

        aes_read(10'd0, 32'h00112233);
        aes_read(10'd1, 32'h44556677);
        aes_read(10'd2, 32'h8899AABB);
        aes_read(10'd3, 32'hCCDDEEFF);

        $display("PASS: AES acessou bloco existente");

        $display("TESTE 6 - Escrita pelo AES");

        aes_write(10'd0, 32'hDEADBEEF);
        aes_read (10'd0, 32'hDEADBEEF);

        $display("PASS: escrita pelo AES");

        $display("TESTE 7 - Exclusao mutua");

        ext_write(10'd0, 32'hFFFFFFFF);

        aes_read(10'd0, 32'hDEADBEEF);

        $display("PASS: escrita externa ignorada");

        $display("TESTE 8 - Retorno do ownership");

        #1;
        mem_sel_aes_i = 1'b0;
        #1;

        ext_read(10'd0, 32'hDEADBEEF);

        aes_write(10'd0, 32'h11111111);

        ext_read(10'd0, 32'hDEADBEEF);

        $display("PASS: dados preservados");
        $display("PASS: escrita AES ignorada");

        $display("TESTE 9 - Capacidade completa");

        for (int i = 0; i < 1024; i++) begin
            ext_write(i[9:0], 32'hA5A50000 + i);
        end

        for (int i = 0; i < 1024; i++) begin
            ext_read(i[9:0], 32'hA5A50000 + i);
        end

        $display("PASS: 1024 palavras verificadas");

        $display("========================================");
        $display("PASS: memoria compartilhada validada.");
        $display("========================================");

        $finish;

    end

    initial begin
        #100000;
        $fatal(1, "FAIL: timeout global");
    end

endmodule
