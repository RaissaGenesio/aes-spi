`timescale 1ns/1ps

module minisoc_pll_mock (

    input  logic       clk_i,
    input  logic       rst_n_i,

    input  logic       enable_i,
    input  logic [1:0] div_sel_i,

    output logic       sys_clk_o,
    output logic       locked_o

);

    // ========================================================
    // Sinais internos
    // ========================================================

    logic [2:0] phase_q;
    logic [1:0] active_div_q;

    logic [3:0] lfsr_q;
    logic [4:0] lock_count_q;

    logic acquiring_q;
    logic selected_clk;

    // ========================================================
    // Funcao auxiliar dos clocks divididos
    // ========================================================

    function automatic logic divided_level (
        input logic [1:0] div_sel,
        input logic [2:0] phase
    );

        case (div_sel)
            2'b01: divided_level = phase[0];
            2'b10: divided_level = phase[1];
            2'b11: divided_level = phase[2];
            default: divided_level = 1'b0;
        endcase

    endfunction

    // ========================================================
    // Controle de aquisicao e divisao
    // ========================================================

    always_ff @(negedge clk_i or negedge rst_n_i) begin

        if (!rst_n_i) begin

            phase_q      <= 3'b0;
            active_div_q <= 2'b0;

            lfsr_q       <= 4'b0001;
            lock_count_q <= 5'b0;

            acquiring_q  <= 1'b0;
            locked_o     <= 1'b0;

        end
        else begin

            // LFSR de 4 bits.
            lfsr_q <= {
                lfsr_q[2:0],
                lfsr_q[3] ^ lfsr_q[2]
            };

            if (locked_o) begin

                // Desabilitacao ou troca de divisor.
                if (!enable_i ||
                    (div_sel_i != active_div_q)) begin

                    // Interrompe o clock em uma fase baixa.
                    if ((active_div_q == 2'b00) ||
                        !divided_level(active_div_q, phase_q) ||
                        !divided_level(active_div_q,
                                       phase_q + 3'd1)) begin

                        locked_o     <= 1'b0;
                        acquiring_q  <= 1'b0;
                        phase_q      <= 3'b0;
                        lock_count_q <= 5'b0;

                    end
                    else begin

                        phase_q <= phase_q + 3'd1;

                    end

                end
                else begin

                    // PLL travado: gera os clocks divididos.
                    phase_q <= phase_q + 3'd1;

                end

            end
            else if (!enable_i) begin

                locked_o     <= 1'b0;
                acquiring_q  <= 1'b0;
                phase_q      <= 3'b0;
                lock_count_q <= 5'b0;

            end
            else if (!acquiring_q ||
                     (div_sel_i != active_div_q)) begin

                // Inicia a aquisicao do PLL.
                active_div_q <= div_sel_i;

                acquiring_q <= 1'b1;

                phase_q <= 3'b0;

                // Atraso pseudoaleatorio de 5 a 19 ciclos.
                lock_count_q <= 5'd4 + {1'b0, lfsr_q};

            end
            else if (lock_count_q == 5'd1) begin

                // Aquisicao concluida.
                lock_count_q <= 5'b0;

                locked_o    <= 1'b1;
                acquiring_q <= 1'b0;

                phase_q <= 3'b0;

            end
            else begin

                lock_count_q <= lock_count_q - 5'd1;

            end

        end

    end

    // ========================================================
    // Selecao da frequencia de saida
    // ========================================================

    always_comb begin

        case (active_div_q)

            2'b00: selected_clk = clk_i;
            2'b01: selected_clk = phase_q[0];
            2'b10: selected_clk = phase_q[1];
            2'b11: selected_clk = phase_q[2];

            default: selected_clk = 1'b0;

        endcase

    end

    // ========================================================
    // Liberacao do clock somente apos o lock
    // ========================================================

    assign sys_clk_o = locked_o ? selected_clk : 1'b0;

endmodule
