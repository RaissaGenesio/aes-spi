`timescale 1ns/1ps

module minisoc_reset_ctrl (

    input  logic sys_clk_i,
    input  logic rst_n_i,
    input  logic pll_locked_i,

    output logic sys_rst_n_o

);

    // ========================================================
    // Sinais internos
    // ========================================================

    logic reset_release_n;

    (* async_reg = "true" *)
    logic [2:0] reset_sync_q;


    // ========================================================
    // Condicao de liberacao do reset
    // ========================================================

    assign reset_release_n = rst_n_i & pll_locked_i;


    // ========================================================
    // Ativacao assincrona e liberacao sincronizada
    // ========================================================

    always_ff @(posedge sys_clk_i or
                negedge reset_release_n) begin

        if (!reset_release_n) begin

            reset_sync_q <= 3'b000;

        end
        else begin

            reset_sync_q <= {reset_sync_q[1:0], 1'b1};

        end

    end


    // ========================================================
    // Reset interno do dominio AES
    // ========================================================

    assign sys_rst_n_o = reset_sync_q[2];

endmodule
