`timescale 1ns/1ps 
import uvm_pkg::*;
`include "uvm_macros.svh"
`include "hello_test.svh"

module hello_top();
    initial begin
        run_test();
    end
        
endmodule 