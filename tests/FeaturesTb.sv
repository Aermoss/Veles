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

module Offset #(parameter AMOUNT = 0, parameter LABEL = "none") (
    input logic [7:0] value,
    output logic [7:0] result,
    inout wire [7:0] bus
);
    assign result = value + 8'(AMOUNT);
    assign bus = value;
endmodule

module FeaturesTb;
    logic clk = 0;
    logic rst = 1;
    logic write = 0;
    logic [3:0] address = 0;
    logic [3:0] lanes = 0;
    logic [31:0] data = 0;
    logic [31:0] word;
    logic [31:0] flipped;
    logic [5:0] ones;
    logic [3:0] pairs;
    logic [31:0] rom_word;
    logic [7:0] count;
    logic [7:0] added;
    logic [15:0] widened;
    logic carry_bit;
    logic [3:0] high_nibble;
    logic [7:0] shifted;
    wire [7:0] bus;
    logic enable = 0;
    logic [7:0] lane_data = 0;
    logic [1:0] select = 0;
    logic [7:0] totals [0:2];
    logic [7:0] picked;
    logic [2:0] flags;
    logic [7:0] first_scaled;
    logic [7:0] grid;
    logic [7:0] mode;
    logic [3:0] counts [0:1];
    logic [7:0] sum;
    integer errors = 0;

    always #5 clk = ~clk;

    Features dut (
        .clk(clk),
        .rst(rst),
        .write(write),
        .address(address),
        .lanes(lanes),
        .data(data),
        .word(word),
        .flipped(flipped),
        .ones(ones),
        .pairs(pairs),
        .rom_word(rom_word),
        .count(count),
        .added(added),
        .widened(widened),
        .carry_bit(carry_bit),
        .high_nibble(high_nibble),
        .shifted(shifted),
        .bus(bus)
    );

    Arrays arrays (
        .clk(clk),
        .rst(rst),
        .enable(enable),
        .data(lane_data),
        .select(select),
        .totals_0(totals[0]),
        .totals_1(totals[1]),
        .totals_2(totals[2]),
        .picked(picked),
        .flags_0(flags[0]),
        .flags_1(flags[1]),
        .flags_2(flags[2]),
        .first_scaled(first_scaled),
        .grid(grid),
        .mode(mode),
        .counts_0(counts[0]),
        .counts_1(counts[1]),
        .sum(sum)
    );

    task automatic check(input string name, input logic [31:0] actual, input logic [31:0] expected);
        if (actual !== expected) begin
            $display("%s: got %h expected %h", name, actual, expected);
            errors = errors + 1;
        end
    endtask

    task automatic store(input logic [3:0] where, input logic [3:0] mask, input logic [31:0] value);
        @(negedge clk);
        {write, address, lanes, data} = {1'b1, where, mask, value};
        @(negedge clk);
        write = 0;
    endtask

    task automatic load(input logic [3:0] where, output logic [31:0] value);
        @(negedge clk);
        address = where;
        @(negedge clk);
        value = word;
    endtask

    logic [31:0] value;

    initial begin
        repeat (2) @(negedge clk);
        rst = 0;

        store(4'd3, 4'b1111, 32'hAABBCCDD);
        store(4'd3, 4'b0010, 32'h00001100);
        store(4'd3, 4'b1000, 32'h77000000);
        load(4'd3, value);
        check("byte lanes", value, 32'h77BB11DD);

        store(4'd5, 4'b0101, 32'h12345678);
        load(4'd5, value);
        check("two lanes", value[23:16], 8'h34);
        check("two lanes low", value[7:0], 8'h78);

        check("count", count, 8'd4);

        data = 32'h80000001;
        #1 check("flipped", flipped, 32'h80000001);
        data = 32'h00000003;
        #1 check("flipped low", flipped, 32'hC0000000);
        data = 32'hF0F00001;
        #1 check("ones", ones, 6'd9);
        data = 32'h01000101;
        #1 check("pairs", pairs, 4'b1011);

        data = 32'h000001FE;
        #1 check("added", added, 8'h01);
        check("carry bit", carry_bit, 1'b1);
        data = 32'h0000017F;
        #1 check("widened", widened, 16'hFF80);
        data = 32'h00000280;
        #1 check("widened negative", widened, 16'hFF82);
        @(negedge clk);
        data = 32'h00003050;
        @(negedge clk);
        check("high nibble", high_nibble, 4'h8);

        for (int i = 0; i < 8; i++) begin
            @(negedge clk);
            address = i;
            @(negedge clk);
            check("rom", rom_word, {8{4'(i + 1)}});
        end

        data = 32'h00000010;
        #1 check("parameter", shifted, 8'h17);
        check("inout", bus, 8'h10);
        check("string parameter", dut.offset.LABEL == "seven", 1'b1);

        @(negedge clk);
        {enable, lane_data} = {1'b1, 8'd5};
        repeat (3) @(negedge clk);
        enable = 0;
        check("array totals 0", totals[0], 8'd15);
        check("array totals 1", totals[1], 8'd18);
        check("array totals 2", totals[2], 8'd21);
        check("array counts 1", counts[1], 4'd3);
        check("array of outputs", sum, 8'(15 + 18 + 21));
        lane_data = 8'd4;

        for (int i = 0; i < 3; i++) begin
            select = i;
            #1 check("array picked", picked, 8'(4 + 2 * i));
        end

        check("array flags", flags, 3'b000);
        lane_data = 8'd9;
        #1 check("array flags high", flags, 3'b110);
        @(negedge clk);
        lane_data = 8'd1;
        #1 check("array delayed", first_scaled, 8'(1 + 9 + 4));
        check("array grid", grid, 8'(2 * 1 + 3));
        check("array generate if", mode, 8'd100);
        value = counts[0];
        @(negedge clk);
        check("array folded if", counts[0], 4'(value + 1));

        if (errors == 0) $display("FEATURES PASS");
        else $display("FEATURES FAIL %0d", errors);
        $finish;
    end
endmodule
