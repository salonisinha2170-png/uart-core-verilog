// Code your testbench here
// or browse Examples
`timescale 1ns/1ps

module tb_uart_top;

    // Change 16 to 868 for 115200 baud
    localparam integer CLKS_PER_BIT = 16;

    reg clk;
    reg rst_n;
    reg tx_start;
    reg [7:0] tx_data;

    wire [7:0] rx_data;
    wire rx_done;
    wire tx_busy;

    // DUT: Complete UART loopback
    uart_top #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .rx_data(rx_data),
        .rx_done(rx_done),
        .tx_busy(tx_busy)
    );

    // 100 MHz clock
    always #5 clk = ~clk;

    // Send one byte and verify reception
    task send_and_check;
        input [7:0] test_data;
        integer cycles;
        begin

            @(negedge clk);
            tx_data = test_data;
            tx_start = 1'b1;

            @(negedge clk);
            tx_start = 1'b0;

            // Wait for receiver completion
            cycles = 0;

            while ((rx_done !== 1'b1) &&
                   (cycles < CLKS_PER_BIT * 12)) begin
                @(negedge clk);
                cycles = cycles + 1;
            end

            if (rx_done !== 1'b1) begin
                $display("TEST FAILED: RX TIMEOUT");
                $fatal;
            end

            else if (rx_data !== test_data) begin
                $display("TEST FAILED: Expected=%h Received=%h",
                         test_data, rx_data);
                $fatal;
            end

            else begin
                $display("TEST PASSED: TX=%h RX=%h",
                         test_data, rx_data);
            end

            // Wait until transmitter becomes idle
            wait(tx_busy == 1'b0);
            @(negedge clk);

        end
    endtask

    initial begin

        $dumpfile("uart_loopback.vcd");
        $dumpvars(0, tb_uart_top);

        clk = 0;
        rst_n = 0;
        tx_start = 0;
        tx_data = 0;

        // Reset
        repeat(5) @(negedge clk);
        rst_n = 1;

        // Test cases
        send_and_check(8'hA5);
        send_and_check(8'hF0);
        send_and_check(8'h96);
        send_and_check(8'h3C);

        $display("--------------------------------");
        $display("ALL UART TESTS PASSED");
        $display("--------------------------------");

        $finish;

    end

endmodule
