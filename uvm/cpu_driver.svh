class cpu_driver extends uvm_driver #(cpu_trans);
    `uvm_component_utils(cpu_driver)
    uvm_analysis_port #(cpu_trans) ap;
    
  // Driver: runs each transaction on the CPU (reset, fill, load, switches, release)
  //         and waits until it halts or times out. Does NOT check results (scoreboard does).
    function new(string name = "cpu_driver", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction : new

    task run_phase(uvm_phase phase);
    forever begin
        seq_item_port.get_next_item(req);              // wait for a transaction
        
        ap.write(req);                                 // send expected value to scoreboard
        
        //req is a handle: a variable that points to one cpu_trans object, the filled-in form you're working on right now.
        // req.test_file, req.switches and so on read that object's values.

        @(negedge hello_top.clk);
        hello_top.reset = 1;     

        repeat (2) @(posedge hello_top.clk);                                        

        hello_top.dut.m1.registers = '{default: 32'hDEADBEEF};
        hello_top.dut.m1.registers[0] = 32'h0;  

        @(negedge hello_top.clk);
        hello_top.dut.dmem = '{default: 32'hDEADBEEF};
        $readmemh({req.hex_dir, req.test_file}, hello_top.dut.dmem);   
        $readmemh({req.hex_dir, req.test_file}, hello_top.dut.imem);   
        hello_top.sw = req.switches;     
        hello_top.rand_mode = (req.kind == RAND_SW);

        hello_top.reset = 0;                           // release: the program runs

        if (req.kind == RAND_SW) begin
            repeat (32) @(posedge hello_top.clk);
            `uvm_info("RAND_SW", "fixed wait done", UVM_LOW)
        end
        else begin
            fork
                begin
                    #400000;
                    `uvm_fatal("TIMEOUT", "halt never came")
                end
                begin
                    wait(hello_top.halt == 1);
                    repeat (12) @(posedge hello_top.clk);
                    `uvm_info("ARCH", "halted successful", UVM_LOW)
                end
            join_any
            disable fork;
        end

        seq_item_port.item_done();                     // done, ready for the next one
    end
    endtask : run_phase

endclass : cpu_driver