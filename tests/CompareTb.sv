/*
 * Copyright 2026-2027 Yusuf Rençber
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

`timescale 1ns / 1ps

module CompareTb;
    localparam CYCLES = 200000;

    logic clk = 0;
    logic rst;
    integer cycle;
    integer errors = 0;

    always #5 clk = ~clk;

    logic [15:0] clks_per_bit;
    logic [7:0] tx_data;
    logic tx_write;
    logic ref_tx_busy, ref_tx_pin;
    logic dut_tx_busy, dut_tx_pin;

    uart_tx uart_ref (
        .clk(clk), .rst(rst), .clks_per_bit(clks_per_bit), .tx_data(tx_data), .tx_write(tx_write),
        .tx_busy(ref_tx_busy), .tx_pin(ref_tx_pin)
    );

    UartTx uart_dut (
        .clk(clk), .rst(rst), .clks_per_bit(clks_per_bit), .tx_data(tx_data), .tx_write(tx_write),
        .tx_busy(dut_tx_busy), .tx_pin(dut_tx_pin)
    );

    logic [31:0] left, right;
    logic [3:0] op;
    logic start;
    logic [31:0] ref_result, dut_result;
    logic ref_ready, dut_ready;

    alu alu_ref (
        .clk(clk), .rst(rst), .left(left), .right(right), .alu_op(alu_op_t'(op)), .start(start),
        .result(ref_result), .ready(ref_ready)
    );

    Alu alu_dut (
        .clk(clk), .rst(rst), .left(left), .right(right), .alu_op(AluOp'(op)), .start(start),
        .result(dut_result), .ready(dut_ready)
    );

    function automatic logic [31:0] operand();
        case ($urandom % 6)
            0: return 32'd0;
            1: return 32'hFFFFFFFF;
            2: return 32'h80000000;
            3: return $urandom % 16;
            default: return $urandom;
        endcase
    endfunction

    always @(negedge clk) begin
        if (!rst) begin
            if (ref_tx_busy !== dut_tx_busy || ref_tx_pin !== dut_tx_pin) begin
                $display("UART mismatch at cycle %0d: busy %b/%b pin %b/%b", cycle, ref_tx_busy, dut_tx_busy, ref_tx_pin, dut_tx_pin);
                errors = errors + 1;
            end

            if (ref_result !== dut_result || ref_ready !== dut_ready) begin
                $display("ALU mismatch at cycle %0d (op %0d, %h, %h): result %h/%h ready %b/%b", cycle, op, left, right, ref_result, dut_result, ref_ready, dut_ready);
                errors = errors + 1;
            end

            if (errors > 10) $fatal(1, "Too many mismatches.");
        end

        tx_write = ($urandom % 8) == 0;
        tx_data = $urandom;
        start = ($urandom % 4) == 0;
        if (($urandom % 3) == 0) op = $urandom;
        left = operand();
        right = operand();
    end

    initial begin
        clks_per_bit = 3;
        rst = 1;
        tx_write = 0;
        start = 0;
        op = 0;
        left = 0;
        right = 0;
        repeat (3) @(posedge clk);
        rst = 0;

        for (cycle = 0; cycle < CYCLES; cycle = cycle + 1) begin
            if (cycle == CYCLES / 2) clks_per_bit = 7;
            @(posedge clk);
        end

        if (errors == 0) begin
            $display("PASS: Veles output matches Svarog for %0d cycles.", CYCLES);
            $finish;
        end

        $fatal(1, "FAIL: %0d mismatches.", errors);
    end
endmodule
