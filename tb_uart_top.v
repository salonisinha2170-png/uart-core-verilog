`timescale 1ns/1ps

module tb_uart_tx();

    reg        clk;
    reg        rst_n;
    reg        tx_start;
    reg [7:0]  tx_data;
    reg        tx_clk_en;     // NAYA: ye pehle missing tha
    wire       tx;
    wire       tx_busy;

    // DUT Link
    uart_tx dut (
        .clk(clk),
        .rst_n(rst_n),
        .tx_clk_en(tx_clk_en),   // NAYA: ab connect hai
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx(tx),
        .tx_busy(tx_busy)
    );

    // Clock Generation
    always #5 clk = ~clk;

    // NAYA: har 16 clock par 1 cycle ka tx_clk_en pulse
    reg [3:0] div_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            div_cnt   <= 4'd0;
            tx_clk_en <= 1'b0;
        end else begin
            if (div_cnt == 4'd15) begin
                div_cnt   <= 4'd0;
                tx_clk_en <= 1'b1;
            end else begin
                div_cnt   <= div_cnt + 1;
                tx_clk_en <= 1'b0;
            end
        end
    end

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_uart_tx);

        clk      = 0;
        rst_n    = 0;
        tx_start = 0;
        tx_data  = 8'b0;

        #20;
        rst_n    = 1;
        #20;

        // TEST CASE 1
        tx_data  = 8'b10100101;
        tx_start = 1;
        #10;
        tx_start = 0;

        #2000;     // BADLA: pehle #120 tha

        // TEST CASE 2
        tx_data  = 8'b11110000;
        tx_start = 1;
        #10;
        tx_start = 0;

        #2000;     // BADLA

        $finish;
    end

endmodule
