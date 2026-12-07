`default_nettype none
`timescale 1ns/1ps
module tb_computeASIC(); 
            reg clk = 0;
            reg reset = 1;
            reg[3:0] switches = 4'b0011;
            wire [3:0] led_reg;

        cpu_top #(.test_file("test_compute.hex"), .addr_bits(6)) dut(.clk(clk), .reset(reset), .switches(switches), .led_reg(led_reg));

        always #0.6 clk = ~clk; // 1.2ns period 

        integer errors = 0;

        initial begin
            #2500; // 2083 cycles 
            $display("TIMEOUT");
            $finish;
        end
        initial begin 
            $dumpfile("computeASIC.vcd");
            $dumpvars(0, tb_computeASIC);
            //$monitor("%0t pc=%h instr=%h", $time, dut.pc, dut.instr);
            #10 reset = 0;

            
            repeat (30) @(posedge clk); // from reset: lui (slot 0), lw (1), sw fetched at slot 13, writes led_reg in MEM ≈ cycle 17. 30 = safe margin
                                        

            //input was 0011 the leds should output 1100 (-5)
            if(dut.led_reg !== 4'b1100)begin 
                $display("FAILED: led_reg = %b, expected 1100", dut.led_reg);
                errors = errors + 1;
            end

            // change the switches mid-run; the loop must pick it up
            switches = 4'b1100;
            repeat (30) @(posedge clk); //30 is enough cycles because worst case is 28 cycles
                                        //16 (one fully cycle through all instrcutions) + 12 (lw→sw)

            // input 1100 and the leds output should 0100 (4)
            if(dut.led_reg !== 4'b0100)begin
                $display("FAILED: led_reg = %b, expected 0100 after switch change", dut.led_reg);
                errors = errors + 1;
            end


            switches = 4'b0000;
            repeat (30) @(posedge clk); 

            // input 0000 and the leds output should 1111 (-8)
            if(dut.led_reg !== 4'b1111)begin
                $display("FAILED: led_reg = %b, expected 1111 after switch change", dut.led_reg);
                errors = errors + 1;
            end


            switches = 4'b1111;
            repeat (30) @(posedge clk); 
                                        

            // input 1111 and the leds output should 0111 (7)
            if(dut.led_reg !== 4'b0111)begin
                $display("FAILED: led_reg = %b, expected 0111 after switch change", dut.led_reg);
                errors = errors + 1;
            end

            switches = 4'b1000;
            repeat (30) @(posedge clk); 
                                        
            // input 1000 and the leds output should 0000 (0)
            if(dut.led_reg !== 4'b0000)begin
                $display("FAILED: led_reg = %b, expected 0000 after switch change", dut.led_reg);
                errors = errors + 1;
            end

            switches = 4'b0111;
            repeat (30) @(posedge clk);                 

            // input 0111 and the leds output should 1000 (-1)
            if(dut.led_reg !== 4'b1000)begin
                $display("FAILED: led_reg = %b, expected 1000 after switch change", dut.led_reg);
                errors = errors + 1;
            end

            if(errors == 0) $display("ALL TEST PASSED");
            else            $display("%0d FAILURES", errors);

            $finish;
        end
endmodule

`default_nettype wire