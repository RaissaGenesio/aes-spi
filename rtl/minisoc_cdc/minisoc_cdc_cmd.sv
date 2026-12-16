`timescale 1ns/1ps

module minisoc_cdc_cmd (

    // ========================================================
    // Dominio de origem: SPI / clk
    // ========================================================

    input logic src_clk_i,
    input logic src_rst_n_i,

    input logic         src_start_i,
    input logic [127:0] src_key_i,
    input logic [127:0] src_iv_i,
    input logic [63:0]  src_counter_i,
    input logic [8:0]   src_num_blocks_i,
    input logic [2:0]   src_mode_i,
    input logic         src_decrypt_i,

    // ========================================================
    // Dominio de destino: AES / sys_clk
    // ========================================================

    input logic dst_clk_i,
    input logic dst_rst_n_i,

    input logic dst_busy_i,

    output logic         dst_start_o,
    output logic [127:0] dst_key_o,
    output logic [127:0] dst_iv_o,
    output logic [63:0]  dst_counter_o,
    output logic [8:0]   dst_num_blocks_o,
    output logic [2:0]   dst_mode_o,
    output logic         dst_decrypt_o,
// Disponibilidade do canal CDC no dominio de origem.
    output logic         src_ready_o

);

    // ========================================================
    // Barramento de configuracao: 333 bits
    // ========================================================

    localparam int CFG_WIDTH = 333;

    logic [CFG_WIDTH-1:0] src_cfg_hold_q;
    logic [CFG_WIDTH-1:0] dst_cfg_q;


    // ========================================================
    // Handshake REQ / ACK
    // ========================================================

    logic req_toggle_q;
    logic ack_toggle_q;

    (* async_reg = "true" *)
    logic [1:0] ack_sync_q;

    (* async_reg = "true" *)
    logic [1:0] req_sync_q;


    // ========================================================
    // Controle de disponibilidade do destino
    // ========================================================

    logic dst_ready_q;
    logic [1:0] init_pipe_q;

    (* async_reg = "true" *)
    logic [1:0] dst_ready_sync_q;


    // ========================================================
    // Controle de comando
    // ========================================================

    logic src_start_d_q;
    logic src_ready;

    logic req_seen_q;
    logic launch_pending_q;

    logic dst_start_q;


    // ========================================================
    // Disponibilidade para receber novo comando
    // ========================================================

    assign src_ready =
        dst_ready_sync_q[1] &&
        (ack_sync_q[1] == req_toggle_q);
    
    assign src_ready_o = src_ready;

    // ========================================================
    // Captura e envio da configuracao no dominio de origem
    // ========================================================

    always_ff @(posedge src_clk_i or negedge src_rst_n_i) begin

        if (!src_rst_n_i) begin

            src_cfg_hold_q <= '0;

            req_toggle_q <= 1'b0;

            ack_sync_q <= 2'b00;
            dst_ready_sync_q <= 2'b00;

            src_start_d_q <= 1'b0;

        end
        else begin

            // Sincroniza ACK e disponibilidade do destino.
            ack_sync_q <= {
                ack_sync_q[0],
                ack_toggle_q
            };

            dst_ready_sync_q <= {
                dst_ready_sync_q[0],
                dst_ready_q
            };

            src_start_d_q <= src_start_i;

            // Aceita somente uma nova borda de START
            // quando o handshake anterior foi concluido.

            if (src_start_i &&
                !src_start_d_q &&
                src_ready) begin

                src_cfg_hold_q <= {
                    src_key_i,
                    src_iv_i,
                    src_counter_i,
                    src_num_blocks_i,
                    src_mode_i,
                    src_decrypt_i
                };

                req_toggle_q <= ~req_toggle_q;

            end

        end

    end


    // ========================================================
    // Recepcao da configuracao no dominio AES
    // ========================================================

    always_ff @(posedge dst_clk_i or negedge dst_rst_n_i) begin

        if (!dst_rst_n_i) begin

            req_sync_q <= 2'b00;
            init_pipe_q <= 2'b00;

            req_seen_q <= 1'b0;
            ack_toggle_q <= 1'b0;

            dst_ready_q <= 1'b0;

            dst_cfg_q <= '0;

            dst_start_q <= 1'b0;
            launch_pending_q <= 1'b0;

        end
        else begin

            // Sincroniza a requisicao.
            req_sync_q <= {
                req_sync_q[0],
                req_toggle_q
            };

            // Aguarda a estabilizacao do sincronizador
            // antes de habilitar novas requisicoes.
            init_pipe_q <= {
                init_pipe_q[0],
                1'b1
            };

            // START e um pulso de um ciclo.
            dst_start_q <= 1'b0;


            // =================================================
            // Inicializacao e recuperacao apos reset
            // =================================================

            if (!dst_ready_q) begin

                if (init_pipe_q[1]) begin

                    // Alinha REQ e ACK.
                    // Requisicoes anteriores ao reset sao descartadas.

                    req_seen_q <= req_sync_q[1];
                    ack_toggle_q <= req_sync_q[1];

                    dst_ready_q <= 1'b1;

                end

                launch_pending_q <= 1'b0;

            end

            // =================================================
            // Operacao normal
            // =================================================

            else begin

                // Protege contra uma segunda requisicao
                // antes de o AES observar o START anterior.

                if (launch_pending_q)
                    launch_pending_q <= 1'b0;


                // Detecta uma nova requisicao.
                if (req_sync_q[1] != req_seen_q) begin

                    // Consome a requisicao.
                    req_seen_q <= req_sync_q[1];

                    // Confirma o recebimento, inclusive
                    // quando o comando for descartado.

                    ack_toggle_q <= req_sync_q[1];


                    // Nao aceita comandos durante BUSY.
                    if (!dst_busy_i && !launch_pending_q) begin

                        // Captura o barramento estavel.
                        dst_cfg_q <= src_cfg_hold_q;

                        // Solicita inicio ao AES.
                        dst_start_q <= 1'b1;

                        launch_pending_q <= 1'b1;

                    end

                end

            end

        end

    end


    // ========================================================
    // Saidas de configuracao
    // ========================================================

    assign dst_key_o        = dst_cfg_q[332:205];
    assign dst_iv_o         = dst_cfg_q[204:77];
    assign dst_counter_o    = dst_cfg_q[76:13];
    assign dst_num_blocks_o = dst_cfg_q[12:4];
    assign dst_mode_o       = dst_cfg_q[3:1];
    assign dst_decrypt_o    = dst_cfg_q[0];

    assign dst_start_o = dst_start_q;

endmodule
