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
        #100;
        `uvm_info("HELLO", "Hello from my first UVM test", UVM_LOW) // (ID = "HELLO", Message, Verbosity: level; prints if at or below the cutoff, default UVM_MEDIUM)
        phase.drop_objection(this);   // tells UVM this test is done; the run phase can end
    endtask : run_phase

endclass : hello_test