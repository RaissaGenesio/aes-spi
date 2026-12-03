`timescale 1ns/1ps

module minisoc_memory (

    // Selecao do proprietario da memoria.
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
    output logic [31:0] aes_rdata_o

);

    // ========================================================
    // Memoria fisica: 1024 palavras de 32 bits
    // ========================================================

    logic [31:0] mem [0:1023];

    // ========================================================
    // Interface interna da memoria
    // ========================================================

    logic        mem_clk;
    logic [9:0]  mem_addr;
    logic [31:0] mem_wdata;
    logic        mem_wr_en;
    logic [31:0] mem_rdata_q;

    // ========================================================
    // Selecao de ownership
    // ========================================================

    assign mem_clk = mem_sel_aes_i ?
                     aes_clk_i : ext_clk_i;

    assign mem_addr = mem_sel_aes_i ?
                      aes_addr_i : ext_addr_i;

    assign mem_wdata = mem_sel_aes_i ?
                       aes_wdata_i : ext_wdata_i;

    assign mem_wr_en = mem_sel_aes_i ?
                       aes_wr_en_i : ext_wr_en_i;

    // ========================================================
    // Memoria single-port sincrona
    // ========================================================

    always_ff @(posedge mem_clk) begin

        if (mem_wr_en) begin

            mem[mem_addr] <= mem_wdata;

        end
        else begin

            mem_rdata_q <= mem[mem_addr];

        end

    end

    // ========================================================
    // Retorno dos dados
    // Somente o proprietario deve utilizar o dado lido.
    // ========================================================

    assign ext_rdata_o = mem_rdata_q;
    assign aes_rdata_o = mem_rdata_q;

endmodule
