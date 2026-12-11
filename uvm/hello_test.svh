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

    function void build_phase(uvm_phase phase); 
        super.build_phase(phase);
        sqr = cpu_sequencer::type_id::create("sqr", this);  //sequencer
        drv = cpu_driver::type_id::create("drv", this);     //driver
        mon = cpu_monitor::type_id::create("mon", this);    //monitor
        scb = cpu_scoreboard::type_id::create("scb", this); //scoreboard
    endfunction : build_phase

    function void connect_phase(uvm_phase phase); 
        drv.seq_item_port.connect(sqr.seq_item_export); // driver's request port → sequencer: lets get_next_item / item_done reach the sequencer
        drv.ap.connect(scb.exp_fifo.analysis_export);   // expected → exp inbox
        mon.ap.connect(scb.act_fifo.analysis_export);   // actual   → act inbox
    endfunction : connect_phase

    task run_phase(uvm_phase phase);
        cpu_seq seq;
        cpu_rand_seq rand_seq;
        phase.raise_objection(this);
        seq = cpu_seq::type_id::create("seq");
        rand_seq = cpu_rand_seq::type_id::create("rand_seq");
        seq.start(sqr);                 // runs seq.body() on the sequencer; returns when the driver is done
        rand_seq.start(sqr);
        phase.drop_objection(this);
    endtask : run_phase


endclass : hello_test