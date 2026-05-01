/*
 * Copyright (c) 2026 Umit Anik
 * SPDX-License-Identifier: Apache-2.0
 *
 * 3x3 unsigned 8-bit matrix multiplier core.
 * Loads A then B (9 bytes each, row-major), computes C = A*B
 * one element at a time (3 MAC cycles per element), and streams
 * each 24-bit result out as 3 bytes (MSB, MID, LSB).
 */

`default_nettype none

module matmul3x3_core (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [7:0]  data_in,
    input  wire        load_en,
    input  wire        start,
    input  wire        read_en,
    output reg  [7:0]  data_out,
    output wire        busy,
    output wire        done,
    output wire        out_valid
);

    localparam [2:0] S_LOAD_A  = 3'd0;
    localparam [2:0] S_LOAD_B  = 3'd1;
    localparam [2:0] S_WAIT    = 3'd2;
    localparam [2:0] S_COMPUTE = 3'd3;
    localparam [2:0] S_READ    = 3'd4;
    localparam [2:0] S_DONE    = 3'd5;

    reg [2:0]  state;

    reg [7:0]  a_mem [0:8];
    reg [7:0]  b_mem [0:8];

    reg [3:0]  load_idx;
    reg [1:0]  i_idx;
    reg [1:0]  j_idx;
    reg [1:0]  k_idx;
    reg [1:0]  byte_idx;
    reg [23:0] acc;
    reg [23:0] result_latch;

    reg load_en_d, start_d, read_en_d;
    wire load_pulse  = load_en  & ~load_en_d;
    wire start_pulse = start    & ~start_d;
    wire read_pulse  = read_en  & ~read_en_d;

    assign busy      = (state == S_LOAD_A) || (state == S_LOAD_B) ||
                       (state == S_COMPUTE);
    assign out_valid = (state == S_READ);
    assign done      = (state == S_DONE);

    wire [3:0] a_addr = {1'b0, i_idx, 1'b0} + {2'b00, i_idx} + {2'b00, k_idx}; // i*3 + k
    wire [3:0] b_addr = {1'b0, k_idx, 1'b0} + {2'b00, k_idx} + {2'b00, j_idx}; // k*3 + j
    wire [15:0] product = a_mem[a_addr] * b_mem[b_addr];

    integer m;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            load_en_d <= 1'b0;
            start_d   <= 1'b0;
            read_en_d <= 1'b0;
        end else begin
            load_en_d <= load_en;
            start_d   <= start;
            read_en_d <= read_en;
        end
    end

    always @(*) begin
        case (byte_idx)
            2'd0:    data_out = result_latch[23:16];
            2'd1:    data_out = result_latch[15:8];
            default: data_out = result_latch[7:0];
        endcase
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= S_LOAD_A;
            load_idx     <= 4'd0;
            i_idx        <= 2'd0;
            j_idx        <= 2'd0;
            k_idx        <= 2'd0;
            byte_idx     <= 2'd0;
            acc          <= 24'd0;
            result_latch <= 24'd0;
            for (m = 0; m < 9; m = m + 1) begin
                a_mem[m] <= 8'd0;
                b_mem[m] <= 8'd0;
            end
        end else begin
            case (state)
                S_LOAD_A: begin
                    if (load_pulse) begin
                        a_mem[load_idx] <= data_in;
                        if (load_idx == 4'd8) begin
                            load_idx <= 4'd0;
                            state    <= S_LOAD_B;
                        end else begin
                            load_idx <= load_idx + 1'b1;
                        end
                    end
                end

                S_LOAD_B: begin
                    if (load_pulse) begin
                        b_mem[load_idx] <= data_in;
                        if (load_idx == 4'd8) begin
                            load_idx <= 4'd0;
                            state    <= S_WAIT;
                        end else begin
                            load_idx <= load_idx + 1'b1;
                        end
                    end
                end

                S_WAIT: begin
                    if (start_pulse) begin
                        i_idx    <= 2'd0;
                        j_idx    <= 2'd0;
                        k_idx    <= 2'd0;
                        acc      <= 24'd0;
                        byte_idx <= 2'd0;
                        state    <= S_COMPUTE;
                    end
                end

                S_COMPUTE: begin
                    if (k_idx == 2'd3) begin
                        result_latch <= acc;
                        acc          <= 24'd0;
                        k_idx        <= 2'd0;
                        byte_idx     <= 2'd0;
                        state        <= S_READ;
                    end else begin
                        acc   <= acc + {8'd0, product};
                        k_idx <= k_idx + 1'b1;
                    end
                end

                S_READ: begin
                    if (read_pulse) begin
                        if (byte_idx == 2'd2) begin
                            byte_idx <= 2'd0;
                            if (j_idx == 2'd2) begin
                                j_idx <= 2'd0;
                                if (i_idx == 2'd2) begin
                                    state <= S_DONE;
                                end else begin
                                    i_idx <= i_idx + 1'b1;
                                    state <= S_COMPUTE;
                                end
                            end else begin
                                j_idx <= j_idx + 1'b1;
                                state <= S_COMPUTE;
                            end
                        end else begin
                            byte_idx <= byte_idx + 1'b1;
                        end
                    end
                end

                S_DONE: begin
                    // hold; only reset returns to LOAD_A
                end

                default: state <= S_LOAD_A;
            endcase
        end
    end

endmodule
