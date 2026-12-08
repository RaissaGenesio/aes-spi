`timescale 1ns/1ps

module minisoc_mem_mux (

    // Selecao do proprietario.
    input logic mem_sel_aes_i,

    // Interface externa.
    input  logic        ext_clk_i,
    input  logic [9:0]  ext_addr_i,
    input  logic [31:0] ext_wdata_i,
    input  logic        ext_wr_en_i,
    output logic [31:0] ext_rdata_o,

    // Interface do AES Engine.
    input  logic        aes_clk_i,
    input  logic [9:0]  aes_addr_i,
    input  logic [31:0] aes_wdata_i,
    input  logic        aes_wr_en_i,
    output logic [31:0] aes_rdata_o,

    // Interface com a memoria fisica.
    output logic        mem_clk_o,
    output logic [9:0]  mem_addr_o,
    output logic [31:0] mem_wdata_o,
    output logic        mem_wr_en_o,
    input  logic [31:0] mem_rdata_i

);

    // Selecao de ownership.
    assign mem_clk_o = mem_sel_aes_i ?
                       aes_clk_i : ext_clk_i;

    assign mem_addr_o = mem_sel_aes_i ?
                        aes_addr_i : ext_addr_i;

    assign mem_wdata_o = mem_sel_aes_i ?
                         aes_wdata_i : ext_wdata_i;

    assign mem_wr_en_o = mem_sel_aes_i ?
                         aes_wr_en_i : ext_wr_en_i;

    // Somente o proprietario deve utilizar o dado lido.
    assign ext_rdata_o = mem_rdata_i;
    assign aes_rdata_o = mem_rdata_i;

endmodule
