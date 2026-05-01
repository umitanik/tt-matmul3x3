/*
 * Copyright (c) 2026 Umit Anik
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_umitanik_matmul3x3 (
    input  wire [7:0] ui_in,    // data byte input
    output wire [7:0] uo_out,   // result byte output
    input  wire [7:0] uio_in,   // control inputs (load_en, start, read_en)
    output wire [7:0] uio_out,  // status outputs (busy, done, out_valid)
    output wire [7:0] uio_oe,   // bit 0..2 are outputs, rest are inputs
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);

    wire load_en = uio_in[3];
    wire start   = uio_in[4];
    wire read_en = uio_in[5];

    wire        busy;
    wire        done;
    wire        out_valid;
    wire [7:0]  data_out;

    matmul3x3_core core (
        .clk      (clk),
        .rst_n    (rst_n),
        .data_in  (ui_in[3:0]),
        .load_en  (load_en),
        .start    (start),
        .read_en  (read_en),
        .data_out (data_out),
        .busy     (busy),
        .done     (done),
        .out_valid(out_valid)
    );

    assign uo_out  = data_out;
    assign uio_out = {5'b00000, out_valid, done, busy};
    assign uio_oe  = 8'b00000111;

    wire _unused = &{ena, uio_in[2:0], uio_in[7:6], ui_in[7:4], 1'b0};

endmodule
