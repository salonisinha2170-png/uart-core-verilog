// Code your design here
`timescale 1ns/1ps

//////////////////////////////////////////////////////////////////////////////////
// 1. UART TRANSMITTER
//////////////////////////////////////////////////////////////////////////////////

module uart_tx #(
    parameter integer CLKS_PER_BIT = 16
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tx_clk_en, // Kept for compatibility
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output reg        tx,
    output reg        tx_busy
);

    localparam IDLE  = 2'b00;
    localparam START = 2'b01;
    localparam DATA  = 2'b10;
    localparam STOP  = 2'b11;

    localparam integer CNT_WIDTH =
        (CLKS_PER_BIT <= 2) ? 1 : $clog2(CLKS_PER_BIT);

    reg [1:0] current_state, next_state;
    reg [7:0] data_reg;
    reg [2:0] bit_index;

    reg [CNT_WIDTH-1:0] bit_cnt;

    wire bit_tick =
        (bit_cnt == CLKS_PER_BIT - 1);

    // Bit timing counter
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            bit_cnt <= 0;
        else if (current_state == IDLE)
            bit_cnt <= 0;
        else if (bit_tick)
            bit_cnt <= 0;
        else
            bit_cnt <= bit_cnt + 1'b1;
    end

    // State register
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            current_state <= IDLE;
        else
            current_state <= next_state;
    end

    // Next-state logic
    always @(*) begin
        next_state = current_state;

        case (current_state)

            IDLE: begin
                if (tx_start)
                    next_state = START;
            end

            START: begin
                if (bit_tick)
                    next_state = DATA;
            end

            DATA: begin
                if (bit_tick && bit_index == 3'd7)
                    next_state = STOP;
            end

            STOP: begin
                if (bit_tick)
                    next_state = IDLE;
            end

            default:
                next_state = IDLE;

        endcase
    end

    // Data register and bit index
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data_reg  <= 8'b0;
            bit_index <= 3'b0;
        end
        else begin

            if (current_state == IDLE && tx_start) begin
                data_reg  <= tx_data;
                bit_index <= 3'b0;
            end

            else if (current_state == DATA && bit_tick) begin
                if (bit_index == 3'd7)
                    bit_index <= 3'b0;
                else
                    bit_index <= bit_index + 1'b1;
            end

        end
    end

    // Output logic
    always @(*) begin
        tx      = 1'b1;
        tx_busy = 1'b0;

        case (current_state)

            IDLE: begin
                tx      = 1'b1;
                tx_busy = 1'b0;
            end

            START: begin
                tx      = 1'b0;
                tx_busy = 1'b1;
            end

            DATA: begin
                tx      = data_reg[bit_index];
                tx_busy = 1'b1;
            end

            STOP: begin
                tx      = 1'b1;
                tx_busy = 1'b1;
            end

            default: begin
                tx      = 1'b1;
                tx_busy = 1'b0;
            end

        endcase
    end

endmodule


//////////////////////////////////////////////////////////////////////////////////
// 2. UART RECEIVER
//////////////////////////////////////////////////////////////////////////////////

module uart_rx #(
    parameter integer CLKS_PER_BIT = 16
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg [7:0]  rx_data,
    output reg        rx_done
);

    localparam IDLE  = 2'b00;
    localparam START = 2'b01;
    localparam DATA  = 2'b10;
    localparam STOP  = 2'b11;

    localparam integer HALF_BIT =
        CLKS_PER_BIT / 2;

    localparam integer CNT_WIDTH =
        (CLKS_PER_BIT <= 2) ? 1 : $clog2(CLKS_PER_BIT);

    reg [1:0] current_state, next_state;

    reg [CNT_WIDTH-1:0] sample_ticks;
    reg [2:0] bit_index;
    reg [7:0] rx_shift_reg;

    wire half_bit_tick =
        (sample_ticks == HALF_BIT - 1);

    wire full_bit_tick =
        (sample_ticks == CLKS_PER_BIT - 1);


    // Two-flop synchronizer
    reg rx_meta, rx_sync;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end
        else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end


    // Sequential logic
    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin
            current_state <= IDLE;
            sample_ticks  <= 0;
            bit_index     <= 0;
            rx_shift_reg  <= 0;
            rx_data       <= 0;
            rx_done       <= 0;
        end

        else begin

            current_state <= next_state;
            rx_done <= 1'b0;

            case (current_state)

                IDLE: begin
                    sample_ticks <= 0;
                    bit_index    <= 0;
                end


                START: begin

                    if (half_bit_tick)
                        sample_ticks <= 0;

                    else
                        sample_ticks <= sample_ticks + 1'b1;

                end


                DATA: begin

                    if (full_bit_tick) begin

                        sample_ticks <= 0;

                        // Receive LSB first
                        rx_shift_reg <=
                            {rx_sync, rx_shift_reg[7:1]};

                        if (bit_index == 3'd7)
                            bit_index <= 0;

                        else
                            bit_index <= bit_index + 1'b1;

                    end

                    else begin
                        sample_ticks <= sample_ticks + 1'b1;
                    end

                end


                STOP: begin

                    if (full_bit_tick) begin

                        sample_ticks <= 0;

                        // Accept only valid HIGH stop bit
                        if (rx_sync == 1'b1) begin
                            rx_data <= rx_shift_reg;
                            rx_done <= 1'b1;
                        end

                    end

                    else begin
                        sample_ticks <= sample_ticks + 1'b1;
                    end

                end


                default: begin
                    sample_ticks <= 0;
                    bit_index <= 0;
                end

            endcase

        end

    end


    // Next-state logic
    always @(*) begin

        next_state = current_state;

        case (current_state)

            IDLE: begin
                if (rx_sync == 1'b0)
                    next_state = START;
            end


            START: begin

                if (half_bit_tick) begin

                    if (rx_sync == 1'b0)
                        next_state = DATA;

                    else
                        next_state = IDLE;

                end

            end


            DATA: begin

                if (full_bit_tick && bit_index == 3'd7)
                    next_state = STOP;

            end


            STOP: begin

                if (full_bit_tick)
                    next_state = IDLE;

            end


            default:
                next_state = IDLE;

        endcase

    end

endmodule


//////////////////////////////////////////////////////////////////////////////////
// 3. UART TOP MODULE - LOOPBACK
//////////////////////////////////////////////////////////////////////////////////

module uart_top #(
    parameter integer CLKS_PER_BIT = 16
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output wire [7:0] rx_data,
    output wire       rx_done,
    output wire       tx_busy
);

    wire tx_to_rx_wire;


    // Transmitter
    uart_tx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) transmitter_inst (

        .clk(clk),
        .rst_n(rst_n),
        .tx_clk_en(1'b0),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx(tx_to_rx_wire),
        .tx_busy(tx_busy)

    );


    // Receiver
    uart_rx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) receiver_inst (

        .clk(clk),
        .rst_n(rst_n),
        .rx(tx_to_rx_wire),
        .rx_data(rx_data),
        .rx_done(rx_done)

    );

endmodule
