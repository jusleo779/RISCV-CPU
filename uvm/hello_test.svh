class hello_test extends uvm_test;
    `uvm_component_utils(hello_test)

    function new(string name = "hello_test", uvm_component parent = null); // parent = the part of the tree this object sits inside. 
                                                                           // null here because the test is the top of the tree; 
                                                                           // parts inside the tree will not have a null parent
        super.new(name, parent);   // passes name and parent up to uvm_test so it records them                                      
    endfunction : new
    

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);  // stops the run phase from ending until it's done 
                                      // if raise_objection is missing, everything after a wait gets cut off
        #10;
        //setup the sentinel values / read the hex files
        $readmemh("../selftest/test_ebreak.hex", hello_top.dut.imem);
        hello_top.dut.m1.registers = '{default: 32'hDEADBEEF};
        hello_top.dut.m1.registers[0] = 32'h0;
        hello_top.dut.dmem = '{default: 32'hDEADBEEF};
        $readmemh("../selftest/test_ebreak.hex", hello_top.dut.dmem);

        hello_top.reset = 0;

        fork 
            begin
            #1000;
            `uvm_fatal("TIMEOUT", "halt never came")
            end
            begin
            wait(hello_top.halt == 1);
            `uvm_info("FILL", $sformatf("x5 = %h", hello_top.dut.m1.registers[5]), UVM_LOW)
            `uvm_info("halted", "halted successful", UVM_LOW) // (ID = "halted", Message, Verbosity: level; prints if at or below the cutoff, default UVM_MEDIUM)
            end
        join_any
        disable fork;
        phase.drop_objection(this);   // tells UVM this test is done; the run phase can end
    endtask : run_phase


endclass : hello_test