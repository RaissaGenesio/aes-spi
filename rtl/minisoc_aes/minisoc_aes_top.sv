`timescale 1ns/1ps

module minisoc_aes_top (

    input logic clk_i,
    input logic rst_n_i,

    // Configuracoes da operacao.
    input logic         start_i,
    input logic [127:0] cfg_key_i,
    input logic [127:0] cfg_iv_i,
    input logic [63:0]  cfg_counter_i,
    input logic [8:0]   cfg_num_blocks_i,
    input logic [2:0]   cfg_mode_i,
    input logic         cfg_decrypt_i,

    // Status do AES Engine.
    output logic       busy_o,
    output logic       done_o,
    output logic       error_o,
    output logic [8:0] blocks_done_o,

    // Interface com a memoria.
    output logic [9:0]  mem_addr_o,
    output logic [31:0] mem_wdata_o,
    output logic        mem_wr_en_o,
    input  logic [31:0] mem_rdata_i

);

    localparam logic [2:0] MODE_ECB = 3'b000;
    localparam logic [2:0] MODE_CBC = 3'b001;
    localparam logic [2:0] MODE_CTR = 3'b101;

    // ========================================================
    // Estados do controlador
    // ========================================================

    typedef enum logic [2:0] {
        IDLE,
        READ_REQ,
        READ_CAPTURE,
        DP_START,
        DP_WAIT,
        WRITE_WORD
    } fsm_state_t;

    fsm_state_t fsm_q;

    // ========================================================
    // Configuracoes capturadas
    // ========================================================

    logic [127:0] key_q;
    logic [127:0] chaining_q;
    logic [63:0]  counter_q;
    logic [2:0]   mode_q;
    logic [8:0]   num_blocks_q;
    logic         decrypt_q;

    // ========================================================
    // Registradores de processamento
    // ========================================================

    logic [127:0] block_q;
    logic [127:0] result_q;

    logic [1:0] word_idx_q;

    // ========================================================
    // Interface do datapath AES
    // ========================================================

    logic         dp_start;
    logic         dp_busy;
    logic         dp_done;
    logic         dp_decrypt;
    logic [127:0] dp_block_out;
    logic [127:0] dp_block_in;

    minisoc_aes_dp u_aes_dp (

        .clk_i     (clk_i),
        .rst_n_i   (rst_n_i),
        .start_i   (dp_start),
        .decrypt_i (dp_decrypt),
        .block_i   (dp_block_in),
        .key_i     (key_q),

        .block_o   (dp_block_out),
        .busy_o    (dp_busy),
        .done_o    (dp_done)

    );

    assign dp_start = (fsm_q == DP_START) && !dp_busy;

    assign busy_o = (fsm_q != IDLE);

    // CTR utiliza sempre o primitive AES encrypt.
    assign dp_decrypt =
        (mode_q == MODE_CTR) ? 1'b0 : decrypt_q;

    // Selecao da entrada conforme o modo.
    always_comb begin

        case (mode_q)

            MODE_CTR:
                dp_block_in = chaining_q ^
                              {64'b0, counter_q};

            MODE_CBC:
                dp_block_in = decrypt_q ?
                              block_q :
                              (block_q ^ chaining_q);

            default:
                dp_block_in = block_q;

        endcase

    end

    // ========================================================
    // Controle da interface de memoria
    // ========================================================

    always_comb begin

        mem_addr_o  = 10'b0;
        mem_wdata_o = 32'b0;
        mem_wr_en_o = 1'b0;

        case (fsm_q)

            READ_REQ, READ_CAPTURE, WRITE_WORD: begin

                mem_addr_o = {
                    blocks_done_o[7:0],
                    word_idx_q
                };

            end

            default: begin
                mem_addr_o = 10'b0;
            end

        endcase

        if (fsm_q == WRITE_WORD) begin

            mem_wr_en_o = 1'b1;

            case (word_idx_q)

                2'd0: mem_wdata_o = result_q[127:96];
                2'd1: mem_wdata_o = result_q[95:64];
                2'd2: mem_wdata_o = result_q[63:32];
                2'd3: mem_wdata_o = result_q[31:0];

                default: mem_wdata_o = 32'b0;

            endcase

        end

    end

    // ========================================================
    // Maquina de estados do AES Engine
    // ========================================================

    always_ff @(posedge clk_i or negedge rst_n_i) begin

        if (!rst_n_i) begin

            fsm_q         <= IDLE;

            key_q         <= 128'b0;
            chaining_q    <= 128'b0;
            counter_q     <= 64'b0;
            mode_q        <= MODE_ECB;
            num_blocks_q  <= 9'b0;
            decrypt_q     <= 1'b0;

            block_q       <= 128'b0;
            result_q      <= 128'b0;

            word_idx_q    <= 2'b0;
            blocks_done_o <= 9'b0;

            done_o        <= 1'b0;
            error_o       <= 1'b0;

        end
        else begin

            case (fsm_q)

                // ============================================
                // Aguarda uma nova operacao
                // ============================================

                IDLE: begin

                    if (start_i) begin

                        done_o        <= 1'b0;
                        error_o       <= 1'b0;
                        blocks_done_o <= 9'b0;
                        word_idx_q    <= 2'b0;

                        if ((cfg_num_blocks_i == 9'd0) ||
                            (cfg_num_blocks_i > 9'd256) ||
                            ((cfg_mode_i != MODE_ECB) &&
                             (cfg_mode_i != MODE_CBC) &&
                             (cfg_mode_i != MODE_CTR))) begin

                            error_o <= 1'b1;
                            done_o  <= 1'b1;

                        end
                        else begin

                            key_q        <= cfg_key_i;
                            chaining_q   <= cfg_iv_i;
                            counter_q    <= cfg_counter_i;
                            mode_q       <= cfg_mode_i;
                            num_blocks_q <= cfg_num_blocks_i;
                            decrypt_q    <= cfg_decrypt_i;

                            fsm_q <= READ_REQ;

                        end

                    end

                end

                // ============================================
                // Solicita leitura sincrona
                // ============================================

                READ_REQ: begin

                    fsm_q <= READ_CAPTURE;

                end

                // ============================================
                // Captura uma palavra de 32 bits
                // ============================================

                READ_CAPTURE: begin

                    case (word_idx_q)

                        2'd0: block_q[127:96] <= mem_rdata_i;
                        2'd1: block_q[95:64]  <= mem_rdata_i;
                        2'd2: block_q[63:32]  <= mem_rdata_i;
                        2'd3: block_q[31:0]   <= mem_rdata_i;

                    endcase

                    if (word_idx_q == 2'd3) begin

                        word_idx_q <= 2'd0;
                        fsm_q      <= DP_START;

                    end
                    else begin

                        word_idx_q <= word_idx_q + 2'd1;
                        fsm_q      <= READ_REQ;

                    end

                end

                // ============================================
                // Inicia o datapath AES
                // ============================================

                DP_START: begin

                    if (!dp_busy)
                        fsm_q <= DP_WAIT;

                end

                // ============================================
                // Aguarda o resultado do datapath
                // ============================================

                DP_WAIT: begin

                    if (dp_done) begin

                        if (mode_q == MODE_CBC) begin

                            if (decrypt_q) begin

                                result_q   <= dp_block_out ^ chaining_q;
                                chaining_q <= block_q;

                            end
                            else begin

                                result_q   <= dp_block_out;
                                chaining_q <= dp_block_out;

                            end

                        end
                        else if (mode_q == MODE_CTR) begin

                            result_q  <= block_q ^ dp_block_out;
                            counter_q <= counter_q + 64'd1;

                        end
                        else begin

                            result_q <= dp_block_out;

                        end
                        word_idx_q <= 2'd0;

                        fsm_q <= WRITE_WORD;

                    end

                end

                // ============================================
                // Escreve o resultado na memoria
                // ============================================

                WRITE_WORD: begin

                    if (word_idx_q == 2'd3) begin

                        blocks_done_o <= blocks_done_o + 9'd1;
                        word_idx_q    <= 2'd0;

                        if ((blocks_done_o + 9'd1) ==
                            num_blocks_q) begin

                            done_o <= 1'b1;
                            fsm_q  <= IDLE;

                        end
                        else begin

                            fsm_q <= READ_REQ;

                        end

                    end
                    else begin

                        word_idx_q <= word_idx_q + 2'd1;

                    end

                end

                default: begin
                    fsm_q   <= IDLE;
                    error_o <= 1'b1;
                    done_o  <= 1'b1;
                end

            endcase

        end

    end

endmodule
