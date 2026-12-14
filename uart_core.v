//////////////////////////////////////////////////////////////////////////////////
// 1. TRANSMITTER MODULE (uart_tx) - FULLY SYNCHRONIZED
//////////////////////////////////////////////////////////////////////////////////
`timescale 1ns/1ps

//////////////////////////////////////////////////////////////////////////////////
// 1. TRANSMITTER (uart_tx) - parameterized bit time
//////////////////////////////////////////////////////////////////////////////////
module uart_tx #(
  parameter integer CLKS_PER_BIT = 16      // 16 = demo, 868 = 115200 baud @ 100 MHz
)(
  input wire        clk,
  input wire        rst_n,
  input wire        tx_clk_en,             // ab use nahi hota (port compatibility ke liye)
  input wire        tx_start,
  input wire [7:0]  tx_data,
  output reg        tx,
  output reg        tx_busy
);

  localparam  IDLE  = 2'b00,
              START = 2'b01,
              DATA  = 2'b10,
              STOP  = 2'b11;

  localparam integer CNT_WIDTH = $clog2(CLKS_PER_BIT);

  reg [1:0] current_state, next_state;
  reg [7:0] data_reg;
  reg [2:0] bit_index;

  reg [CNT_WIDTH-1:0] bit_cnt;
  wire bit_tick = (bit_cnt == CLKS_PER_BIT - 1);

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

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) current_state <= IDLE;
    else        current_state <= next_state;
  end

  always @(*) begin
    next_state = current_state;
    case (current_state)
      IDLE:  if (tx_start) next_state = START;
      START: if (bit_tick) next_state = DATA;
      DATA:  if (bit_tick && (bit_index == 3'b111)) next_state = STOP;
      STOP:  if (bit_tick) next_state = IDLE;
      default:             next_state = IDLE;
    endcase
  end

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      bit_index <= 3'b000;
      data_reg  <= 8'b00000000;
    end else begin
      if (current_state == IDLE && tx_start) begin
        data_reg  <= tx_data;
        bit_index <= 3'b000;
      end
      else if (current_state == DATA && bit_tick) begin
        bit_index <= bit_index + 1'b1;
      end
    end
  end

  always @(*) begin
    case (current_state)
      IDLE:    begin tx = 1'b1;                 tx_busy = 1'b0; end
      START:   begin tx = 1'b0;                 tx_busy = 1'b1; end
      DATA:    begin tx = data_reg[bit_index];  tx_busy = 1'b1; end
      STOP:    begin tx = 1'b1;                 tx_busy = 1'b1; end
      default: begin tx = 1'b1;                 tx_busy = 1'b0; end
    endcase
  end

endmodule


//////////////////////////////////////////////////////////////////////////////////
// 2. RECEIVER (uart_rx) - parameterized, with 2-flop input synchronizer
//////////////////////////////////////////////////////////////////////////////////
module uart_rx #(
  parameter integer CLKS_PER_BIT = 16
)(
  input  wire       clk,
  input  wire       rst_n,
  input  wire       rx,
  output reg  [7:0] rx_data,
  output reg        rx_done
);

  localparam IDLE  = 2'b00,
             START = 2'b01,
             DATA  = 2'b10,
             STOP  = 2'b11;

  localparam integer HALF_BIT  = CLKS_PER_BIT / 2;
  localparam integer CNT_WIDTH = $clog2(CLKS_PER_BIT);

  reg [1:0] current_state, next_state;
  reg [CNT_WIDTH-1:0] sample_ticks;
  reg [2:0] bit_index;
  reg [7:0] rx_shift_reg;

  wire half_bit_tick = (sample_ticks == HALF_BIT - 1);
  wire full_bit_tick = (sample_ticks == CLKS_PER_BIT - 1);

  // 2-flop synchronizer (rx asynchronous input ke liye)
  reg rx_meta, rx_sync;
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rx_meta <= 1'b1;
      rx_sync <= 1'b1;
    end else begin
      rx_meta <= rx;
      rx_sync <= rx_meta;
    end
  end

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      current_state <= IDLE;
      sample_ticks  <= 0;
      bit_index     <= 3'b000;
      rx_shift_reg  <= 8'b00000000;
      rx_data       <= 8'b00000000;
      rx_done       <= 1'b0;
    end else begin
      rx_done       <= 1'b0;
      current_state <= next_state;

      case (current_state)
        IDLE: begin
          sample_ticks <= 0;
          bit_index    <= 3'b000;
        end
        START: begin
          if (half_bit_tick) sample_ticks <= 0;
          else               sample_ticks <= sample_ticks + 1'b1;
        end
        DATA: begin
          if (full_bit_tick) begin
            sample_ticks <= 0;
            rx_shift_reg <= {rx_sync, rx_shift_reg[7:1]};
            if (bit_index == 3'b111) bit_index <= 3'b000;
            else                     bit_index <= bit_index + 1'b1;
          end else begin
            sample_ticks <= sample_ticks + 1'b1;
          end
        end
        STOP: begin
          if (full_bit_tick) begin
            sample_ticks <= 0;
            rx_data      <= rx_shift_reg;
            rx_done      <= 1'b1;
          end else begin
            sample_ticks <= sample_ticks + 1'b1;
          end
        end
      endcase
    end
  end

  always @(*) begin
    next_state = current_state;
    case (current_state)
      IDLE: begin
        if (rx_sync == 1'b0) next_state = START;
      end
      START: begin
        if (half_bit_tick) begin
          if (rx_sync == 1'b0) next_state = DATA;
          else                 next_state = IDLE;
        end
      end
      DATA: begin
        if (full_bit_tick && bit_index == 3'b111) next_state = STOP;
      end
      STOP: begin
        if (full_bit_tick) next_state = IDLE;
      end
      default: next_state = IDLE;
    endcase
  end

endmodule


//////////////////////////////////////////////////////////////////////////////////
// 3. TOP (uart_top) - loopback, parameter pass-through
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

  uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) transmitter_inst (
    .clk(clk),
    .rst_n(rst_n),
    .tx_clk_en(1'b0),
    .tx_start(tx_start),
    .tx_data(tx_data),
    .tx(tx_to_rx_wire),
    .tx_busy(tx_busy)
  );

  uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) receiver_inst (
    .clk(clk),
    .rst_n(rst_n),
    .rx(tx_to_rx_wire),
    .rx_data(rx_data),
    .rx_done(rx_done)
  );

endmodule
