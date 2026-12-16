`timescale 1ns/1ps

module minisoc_top (

    // CLK
    input logic clk,

    // RESET
    input logic rst_n,

    // SPI
    input  logic spi_sclk,
    input  logic spi_cs_n,
    input  logic spi_mosi,
    output logic spi_miso,

    // MEMORY DATA
    input  logic        mem_clk,
    input  logic [31:0] mem_i_data,
    input  logic        mem_i_wr_en,
    input  logic [9:0]  mem_i_addr,
    output logic [31:0] mem_o_data

);

    // ========================================================
    // Clock e reset
    // ========================================================

    logic sys_clk;
    logic sys_rst_n;

    logic       pll_enable;
    logic [1:0] pll_div_sel;
    logic       pll_locked;


    // ========================================================
    // Configuracoes do AES - dominio de controle
    // ========================================================

    logic [127:0] cfg_key_ref;
    logic [127:0] cfg_iv_ref;
    logic [63:0]  cfg_counter_ref;
    logic [8:0]   cfg_num_blocks_ref;
    logic [2:0]   cfg_mode_ref;
    logic         cfg_decrypt_ref;

    logic aes_start_ref;
    logic aes_start_sys;

    logic cdc_ready;

    logic [127:0] cfg_key_sys;
    logic [127:0] cfg_iv_sys;
    logic [63:0]  cfg_counter_sys;
    logic [8:0]   cfg_num_blocks_sys;
    logic [2:0]   cfg_mode_sys;
    logic         cfg_decrypt_sys;


    // ========================================================
    // Status do AES
    // ========================================================

    logic       aes_busy_sys;
    logic       aes_done_sys;
    logic       aes_error_sys;
    logic [8:0] aes_blocks_done_sys;

    logic       aes_busy_spi;
    logic       aes_done_spi;
    logic       aes_error_spi;
    logic [8:0] aes_blocks_done_spi;


    // ========================================================
    // Controle de ownership
    // ========================================================

    logic mem_sel_aes_req;
    logic mem_sel_aes_eff;


    // ========================================================
    // Interface AES -> MUX
    // ========================================================

    logic [9:0]  aes_mem_addr;
    logic [31:0] aes_mem_wdata;
    logic        aes_mem_wr_en;
    logic [31:0] aes_mem_rdata;


    // ========================================================
    // Interface MUX -> Memoria
    // ========================================================

    logic        shared_mem_clk;
    logic [9:0]  shared_mem_addr;
    logic [31:0] shared_mem_wdata;
    logic        shared_mem_wr_en;
    logic [31:0] shared_mem_rdata;


    // ========================================================
    // Controles provisorios da integracao estrutural
    // ========================================================

    // Memoria mantida sob controle externo ate a
    // implementacao da comutacao segura de ownership.
    assign mem_sel_aes_eff = 1'b0;


    // ========================================================
    // SPI Front-End
    // ========================================================

    minisoc_spi u_spi (

        .clk_i             (clk),
        .rst_n_i           (rst_n),

        .spi_sclk_i        (spi_sclk),
        .spi_cs_n_i        (spi_cs_n),
        .spi_mosi_i        (spi_mosi),
        .spi_miso_o        (spi_miso),

        .cfg_key_o         (cfg_key_ref),
        .cfg_iv_o          (cfg_iv_ref),
        .cfg_counter_o     (cfg_counter_ref),
        .cfg_num_blocks_o  (cfg_num_blocks_ref),
        .cfg_mode_o        (cfg_mode_ref),
        .cfg_decrypt_o     (cfg_decrypt_ref),

        .aes_start_o       (aes_start_ref),

        // Conexoes provisorias: substituir pelo CDC
        // de status antes de liberar o AES.
        .aes_busy_i        (aes_busy_spi),
        .aes_done_i        (aes_done_spi),
        .aes_error_i       (aes_error_spi),
        .aes_blocks_done_i (aes_blocks_done_spi),

        .mem_sel_aes_o     (mem_sel_aes_req),
        .pll_enable_o      (pll_enable),
        .pll_div_sel_o     (pll_div_sel),

        .pll_locked_i      (pll_locked),
        .cdc_ready_i       (cdc_ready)

    );


    // ========================================================
    // PLL Mock
    // ========================================================

    minisoc_pll_mock u_pll (

        .clk_i     (clk),
        .rst_n_i   (rst_n),

        .enable_i  (pll_enable),
        .div_sel_i (pll_div_sel),

        .sys_clk_o (sys_clk),
        .locked_o  (pll_locked)

    );


    // ========================================================
    // Controlador de reset interno
    // ========================================================

    minisoc_reset_ctrl u_reset_ctrl (

        .sys_clk_i    (sys_clk),
        .rst_n_i      (rst_n),
        .pll_locked_i (pll_locked),
        .sys_rst_n_o  (sys_rst_n)

    );


    // ========================================================
    // CDC de comando SPI -> AES
    // ========================================================

    minisoc_cdc_cmd u_cdc_cmd (

        .src_clk_i        (clk),
        .src_rst_n_i      (rst_n),

        .src_start_i      (aes_start_ref),
        .src_key_i        (cfg_key_ref),
        .src_iv_i         (cfg_iv_ref),
        .src_counter_i    (cfg_counter_ref),
        .src_num_blocks_i (cfg_num_blocks_ref),
        .src_mode_i       (cfg_mode_ref),
        .src_decrypt_i    (cfg_decrypt_ref),

        .dst_clk_i        (sys_clk),
        .dst_rst_n_i      (sys_rst_n),
        .dst_busy_i       (aes_busy_sys),

        .dst_start_o      (aes_start_sys),
        .dst_key_o        (cfg_key_sys),
        .dst_iv_o         (cfg_iv_sys),
        .dst_counter_o    (cfg_counter_sys),
        .dst_num_blocks_o (cfg_num_blocks_sys),
        .dst_mode_o       (cfg_mode_sys),
        .dst_decrypt_o    (cfg_decrypt_sys),

        .src_ready_o      (cdc_ready)

    );


    // ========================================================
    // CDC de status AES -> SPI
    // ========================================================

    minisoc_cdc_status u_cdc_status (

        // Dominio de origem: AES / sys_clk
        .src_clk_i          (sys_clk),
        .src_rst_n_i        (sys_rst_n),

        .src_busy_i         (aes_busy_sys),
        .src_done_i         (aes_done_sys),
        .src_error_i        (aes_error_sys),
        .src_blocks_done_i  (aes_blocks_done_sys),

        // Dominio de destino: SPI / clk
        .dst_clk_i          (clk),
        .dst_rst_n_i        (rst_n),

        .dst_busy_o         (aes_busy_spi),
        .dst_done_o         (aes_done_spi),
        .dst_error_o        (aes_error_spi),
        .dst_blocks_done_o  (aes_blocks_done_spi)

    );


    // ========================================================
    // AES Engine
    // ========================================================

    minisoc_aes_top u_aes (

        .clk_i            (sys_clk),
        .rst_n_i          (sys_rst_n),

        .start_i          (aes_start_sys),

        // Configuracoes capturadas pelo CDC no dominio sys_clk.
        .cfg_key_i        (cfg_key_sys),
        .cfg_iv_i         (cfg_iv_sys),
        .cfg_counter_i    (cfg_counter_sys),
        .cfg_num_blocks_i (cfg_num_blocks_sys),
        .cfg_mode_i       (cfg_mode_sys),
        .cfg_decrypt_i    (cfg_decrypt_sys),

        .busy_o           (aes_busy_sys),
        .done_o           (aes_done_sys),
        .error_o          (aes_error_sys),
        .blocks_done_o    (aes_blocks_done_sys),

        .mem_addr_o       (aes_mem_addr),
        .mem_wdata_o      (aes_mem_wdata),
        .mem_wr_en_o      (aes_mem_wr_en),
        .mem_rdata_i      (aes_mem_rdata)

    );


    // ========================================================
    // Multiplexador da memoria compartilhada
    // ========================================================

    minisoc_mem_mux u_mem_mux (

        .mem_sel_aes_i (mem_sel_aes_eff),

        // Interface externa
        .ext_clk_i     (mem_clk),
        .ext_addr_i    (mem_i_addr),
        .ext_wdata_i   (mem_i_data),
        .ext_wr_en_i   (mem_i_wr_en),
        .ext_rdata_o   (mem_o_data),

        // Interface AES
        .aes_clk_i     (sys_clk),
        .aes_addr_i    (aes_mem_addr),
        .aes_wdata_i   (aes_mem_wdata),
        .aes_wr_en_i   (aes_mem_wr_en),
        .aes_rdata_o   (aes_mem_rdata),

        // Interface com a memoria
        .mem_clk_o     (shared_mem_clk),
        .mem_addr_o    (shared_mem_addr),
        .mem_wdata_o   (shared_mem_wdata),
        .mem_wr_en_o   (shared_mem_wr_en),
        .mem_rdata_i   (shared_mem_rdata)

    );


    // ========================================================
    // Memoria compartilhada
    // ========================================================

    minisoc_memory u_memory (

        .clk_i   (shared_mem_clk),
        .addr_i  (shared_mem_addr),
        .wdata_i (shared_mem_wdata),
        .wr_en_i (shared_mem_wr_en),
        .rdata_o (shared_mem_rdata)

    );

endmodule
