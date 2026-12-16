`timescale 1ns/1ps

module minisoc_cdc_status (

    // Dominio AES
    input logic src_clk_i,
    input logic src_rst_n_i,

    input logic       src_busy_i,
    input logic       src_done_i,
    input logic       src_error_i,
    input logic [8:0] src_blocks_done_i,

    // Dominio SPI
    input logic dst_clk_i,
    input logic dst_rst_n_i,

    output logic       dst_busy_o,
    output logic       dst_done_o,
    output logic       dst_error_o,
    output logic [8:0] dst_blocks_done_o

);

    // ========================================================
    // Codificacao Gray do contador
    // ========================================================

    logic [8:0] src_blocks_gray_q;
    logic src_busy_cdc_q;
    logic src_done_cdc_q;
    logic src_error_cdc_q;
    
	always_ff @(posedge src_clk_i or negedge src_rst_n_i) begin

        if (!src_rst_n_i) begin

            src_blocks_gray_q <= 9'b0;

            src_busy_cdc_q  <= 1'b0;
            src_done_cdc_q  <= 1'b0;
            src_error_cdc_q <= 1'b0;

        end
        else begin

            src_blocks_gray_q <=
                src_blocks_done_i ^
                (src_blocks_done_i >> 1);

            src_busy_cdc_q  <= src_busy_i;
            src_done_cdc_q  <= src_done_i;
            src_error_cdc_q <= src_error_i;

        end

    end

    // ========================================================
    // Sincronizadores de status
    // ========================================================

    (* async_reg = "true" *)
    logic [1:0] busy_sync_q;

    (* async_reg = "true" *)
    logic [1:0] done_sync_q;

    (* async_reg = "true" *)
    logic [1:0] error_sync_q;

    (* async_reg = "true" *)
    logic [8:0] blocks_gray_meta_q;

    (* async_reg = "true" *)
    logic [8:0] blocks_gray_sync_q;


    always_ff @(posedge dst_clk_i or negedge dst_rst_n_i) begin

        if (!dst_rst_n_i) begin

            busy_sync_q       <= 2'b00;
            done_sync_q       <= 2'b00;
            error_sync_q      <= 2'b00;

            blocks_gray_meta_q <= 9'b0;
            blocks_gray_sync_q <= 9'b0;

        end

        else begin

            busy_sync_q <= {
                busy_sync_q[0],
                src_busy_cdc_q
            };

            done_sync_q <= {
                done_sync_q[0],
                src_done_cdc_q
            };

            error_sync_q <= {
                error_sync_q[0],
                src_error_cdc_q
            };

            blocks_gray_meta_q <= src_blocks_gray_q;

            blocks_gray_sync_q <= blocks_gray_meta_q;

        end

    end


    // ========================================================
    // Conversao Gray -> Binario
    // ========================================================

    function automatic logic [8:0] gray_to_binary (
        input logic [8:0] gray
    );

        integer i;

        begin

            gray_to_binary[8] = gray[8];

            for (i = 7; i >= 0; i = i - 1)
                gray_to_binary[i] =
                    gray_to_binary[i+1] ^ gray[i];

        end

    endfunction


    // ========================================================
    // Saidas no dominio SPI
    // ========================================================

    assign dst_busy_o  = busy_sync_q[1];
    assign dst_done_o  = done_sync_q[1];
    assign dst_error_o = error_sync_q[1];

    assign dst_blocks_done_o =
        gray_to_binary(blocks_gray_sync_q);


endmodule
