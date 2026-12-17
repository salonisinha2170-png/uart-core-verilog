# UART Transmitter and Receiver with Loopback Verification

A Verilog-based implementation of a Universal Asynchronous Receiver-Transmitter (UART) featuring an FSM-based transmitter, a synchronized receiver, parameterized bit timing, and a top-level loopback architecture.

The project demonstrates fundamental RTL design concepts, serial communication, finite state machines, clock-cycle-based timing, and functional verification.

## 🛠️ System Architecture

### 1. UART Transmitter (`uart_tx`)

- Converts 8-bit parallel data into a serial bitstream.
- Implements the standard UART 8N1 frame format:
  - 1 Start bit (Logic 0)
  - 8 Data bits (LSB first)
  - 1 Stop bit (Logic 1)
- Uses a four-state FSM:
  - IDLE
  - START
  - DATA
  - STOP
- Uses an internal bit counter to control transmission timing.
- Provides a `tx_busy` signal to indicate active transmission.

### 2. UART Receiver (`uart_rx`)

- Converts incoming serial data into an 8-bit parallel output.
- Uses a two-flop synchronizer to reduce metastability propagation when sampling the asynchronous RX input.
- Validates the start bit by sampling near its center.
- Samples incoming data bits at one-bit intervals.
- Uses a shift register to reconstruct the received byte.
- Validates the stop bit before accepting the received data.
- Generates an `rx_done` pulse after successful reception.

### 3. Top-Level Integration (`uart_top`)

- Integrates the UART transmitter and receiver.
- Uses a direct loopback connection from TX output to RX input.
- Supports configurable bit timing through the `CLKS_PER_BIT` parameter.
- Enables end-to-end testing of serial transmission and reception.

## 🔬 Simulation and Verification

The design was tested using a Verilog testbench with a 100 MHz clock.

### Simulation Configuration

| Parameter | Value |
|---|---|
| Clock frequency | 100 MHz |
| Clock period | 10 ns |
| CLKS_PER_BIT | 16 |
| UART data width | 8 bits |
| Frame format | 8N1 |

### Test Cases

The testbench sends multiple data patterns through the transmitter and checks whether the receiver reconstructs the original data correctly.

| Test Case | Transmitted Data |
|---|---|
| 1 | `8'hA5` |
| 2 | `8'hF0` |
| 3 | `8'h96` |
| 4 | `8'h3C` |

### Verification Features

- Automated data transmission using a reusable testbench task.
- Comparison of transmitted and received data.
- Timeout detection to identify unsuccessful reception.
- PASS/FAIL messages for test results.
- VCD waveform generation for signal-level inspection.

## 💻 Tools and Technologies

- Verilog HDL
- RTL Design
- Finite State Machines (FSM)
- UART Serial Communication
- Clock-cycle-based timing
- Aldec Riviera-PRO / compatible Verilog simulator
- EPWave waveform viewer

## 🎯 Key Learning Outcomes

- Understanding UART communication and the 8N1 protocol.
- Designing FSM-based transmitter and receiver modules.
- Implementing parameterized timing using counters.
- Understanding asynchronous input synchronization.
- Implementing serial-to-parallel and parallel-to-serial conversion.
- Developing testbenches for functional verification.
- Debugging RTL designs using simulation waveforms.

## 🚀 Future Improvements

- Configurable parity generation and checking.
- Error detection and reporting.
- More extensive verification with invalid start and stop bits.
- Configurable data width.
- FIFO-based buffering for continuous data transfer.
