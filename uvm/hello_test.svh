class hello_test extends uvm_test;
    `uvm_component_utils(hello_test)

    function new(string name = "hello_test", uvm_component parent = null); // parent = the part of the tree this object sits inside. 
                                                                           // null here because the test is the top of the tree; 
                                                                           // parts inside the tree will not have a null parent
        super.new(name, parent);   // passes name and parent up to uvm_test so it records them                                      
    endfunction : new
    
    cpu_sequencer sqr;
    cpu_driver    drv;
    cpu_monitor mon;
    cpu_scoreboard scb;

    function void build_phase(uvm_phase phase); //creates the sequencer and driver under the test
        super.build_phase(phase);
        sqr = cpu_sequencer::type_id::create("sqr", this);
        drv = cpu_driver::type_id::create("drv", this);
        mon = cpu_monitor::type_id::create("mon", this);
        scb = cpu_scoreboard::type_id::create("scb", this);
    endfunction : build_phase

    function void connect_phase(uvm_phase phase); //connects the driver's port to the sequencer
        drv.seq_item_port.connect(sqr.seq_item_export);
        drv.ap.connect(scb.exp_fifo.analysis_export);   // expected → exp inbox
        mon.ap.connect(scb.act_fifo.analysis_export);   // actual   → act inbox
    endfunction : connect_phase

    task run_phase(uvm_phase phase);
        cpu_seq seq;
        phase.raise_objection(this);
        seq = cpu_seq::type_id::create("seq");
        seq.start(sqr);                 // runs seq.body() on the sequencer; returns when the driver is done
        phase.drop_objection(this);
    endtask : run_phase


endclass : hello_test