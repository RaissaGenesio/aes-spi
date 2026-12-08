`timescale 1ns/1ps

module minisoc_memory (

    input  logic        clk_i,
    input  logic [9:0]  addr_i,
    input  logic [31:0] wdata_i,
    input  logic        wr_en_i,
    output logic [31:0] rdata_o

);

    // Memoria fisica: 1024 palavras de 32 bits.
    logic [31:0] mem [0:1023];

    // Memoria single-port sincrona, sem reset.
    always_ff @(posedge clk_i) begin

        if (wr_en_i) begin

            mem[addr_i] <= wdata_i;

        end
        else begin

            rdata_o <= mem[addr_i];

        end

    end

endmodule
