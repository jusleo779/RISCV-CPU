`timescale 1ns/1ps 
import uvm_pkg::*;
`include "uvm_macros.svh"
`include "cpu_trans.svh"
`include "cpu_driver.svh"
`include "hello_test.svh"

module hello_top();
    logic clk = 0;
    logic reset = 1;
    logic [3:0] sw = 4'b0000;
    logic [3:0] led;
    logic halt;  
    
    always #5 clk = ~clk;

    cpu_top dut (.clk(clk), .reset(reset), .switches(sw[3:0]), .led_reg(led), .halted(halt));
    initial begin
        run_test();
    end
    
endmodule 