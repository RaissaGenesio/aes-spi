`timescale 1ns/1ps

module minisoc_cdc_status_tb;

    logic src_clk = 1'b0;
    logic dst_clk = 1'b0;

    always #5 src_clk = ~src_clk;
    always #7 dst_clk = ~dst_clk;

    logic src_rst_n;
    logic dst_rst_n;

    logic src_busy;
    logic src_done;
    logic src_error;
    logic [8:0] src_blocks_done;

    logic dst_busy;
    logic dst_done;
    logic dst_error;
    logic [8:0] dst_blocks_done;

    integer cycle_counter = 0;
    integer i;

    minisoc_cdc_status dut (

        .src_clk_i          (src_clk),
        .src_rst_n_i        (src_rst_n),

        .src_busy_i         (src_busy),
        .src_done_i         (src_done),
        .src_error_i        (src_error),
        .src_blocks_done_i  (src_blocks_done),

        .dst_clk_i          (dst_clk),
        .dst_rst_n_i        (dst_rst_n),

        .dst_busy_o         (dst_busy),
        .dst_done_o         (dst_done),
        .dst_error_o        (dst_error),
        .dst_blocks_done_o  (dst_blocks_done)

    );

    task automatic wait_dst_cycles(input integer cycles);

        integer k;

        begin
            for (k = 0; k < cycles; k = k + 1) begin
                @(posedge dst_clk)
                    cycle_counter = cycle_counter + 1;
            end

            @(negedge dst_clk)
                cycle_counter = cycle_counter;
        end

    endtask


    task automatic drive_status(
        input logic busy,
        input logic done,
        input logic error,
        input logic [8:0] blocks
    );

        begin
            @(negedge src_clk) begin
                src_busy        = busy;
                src_done        = done;
                src_error       = error;
                src_blocks_done = blocks;
            end
        end

    endtask


    initial begin

        src_rst_n = 1'b0;
        dst_rst_n = 1'b0;

        src_busy = 1'b0;
        src_done = 1'b0;
        src_error = 1'b0;
        src_blocks_done = 9'd0;

        #40 src_rst_n = 1'b1;
        dst_rst_n = 1'b1;

        wait_dst_cycles(4);

        if ({dst_busy, dst_done, dst_error} !== 3'b000)
            $fatal(1, "FAIL: reset dos status");

        $display("[PASS] Reset dos dominios");


        // TESTE 1 - Status em nivel alto

        drive_status(1, 1, 1, 0);
        wait_dst_cycles(4);

        if ({dst_busy, dst_done, dst_error} !== 3'b111)
            $fatal(1, "FAIL: sincronizacao dos status");

        $display("[PASS] BUSY, DONE e ERROR");


        // TESTE 2 - Retorno dos status para zero

        drive_status(0, 0, 0, 0);
        wait_dst_cycles(4);

        if ({dst_busy, dst_done, dst_error} !== 3'b000)
            $fatal(1, "FAIL: limpeza dos status");

        $display("[PASS] Limpeza dos status");


        // TESTE 3 - Contador Gray completo

        for (i = 1; i <= 511; i = i + 1) begin

            drive_status(0, 0, 0, i[8:0]);

            wait_dst_cycles(4);

            if (dst_blocks_done !== i[8:0])
                $fatal(
                    1,
                    "FAIL: contador esperado=%0d recebido=%0d",
                    i,
                    dst_blocks_done
                );

        end

        $display("[PASS] Contador Gray: 0 a 511");


        // TESTE 4 - Overflow e retorno a zero

        drive_status(0, 0, 0, 9'd0);

        wait_dst_cycles(4);

        if (dst_blocks_done !== 9'd0)
            $fatal(1, "FAIL: overflow do contador");

        $display("[PASS] Retorno de 511 para 0");


        $display("");
        $display("========================================");
        $display("CDC STATUS: TODOS OS TESTES PASSARAM");
        $display("========================================");

        $finish;

    end

endmodule
