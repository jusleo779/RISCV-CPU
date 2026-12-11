`timescale 1ns/1ps 
import uvm_pkg::*;
`include "uvm_macros.svh"
`include "cpu_trans.svh"   // used by everything below
`include "cpu_seq.svh"     // uses cpu_trans
`include "cpu_rand_seq.svh"
`include "cpu_driver.svh"  // uses cpu_trans
`include "cpu_monitor.svh"
`include "cpu_scoreboard.svh"
`include "hello_test.svh"  // uses cpu_sequencer, cpu_driver, cpu_seq"

module hello_top();
    logic clk = 0;
    logic reset = 1;
    logic [3:0] sw = 4'b0000;
    logic [3:0] led;
    logic halt;  
    logic rand_mode;
    
    always #5 clk = ~clk;

    cpu_top#(.addr_bits(18)) dut(.clk(clk), .reset(reset), .switches(sw[3:0]), .led_reg(led), .halted(halt));

    assert property (@(posedge clk) reset |=> !halt)
        else `uvm_error("SVA", "halted not cleared after reset");
    initial begin
        run_test();
    end
    
endmodule 