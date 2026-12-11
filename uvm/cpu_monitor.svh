class cpu_monitor extends uvm_monitor;
    `uvm_component_utils(cpu_monitor)

    uvm_analysis_port #(cpu_trans) ap;   // broadcasts snapshots to whoever listens

    function new(string name = "cpu_monitor", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);            // ports use new(), not the factory
    endfunction : build_phase

    task run_phase(uvm_phase phase);
        cpu_trans t;
        forever begin
            wait (hello_top.reset == 1);                       // a new program is being set up
            wait (hello_top.reset == 0);                       // ...and released
            if(! hello_top.rand_mode)begin
                wait (hello_top.halt == 1);                    // program finished 
                `uvm_info("MON", "saw halt rise", UVM_HIGH)                     
                repeat (10) @(posedge hello_top.clk)           // drain pipeline
                t = cpu_trans::type_id::create("t");
                t.act_regs = hello_top.dut.m1.registers;       // copy all 32 at once
                ap.write(t);                                   // send the snapshot
                `uvm_info("MON", "snapshot sent", UVM_HIGH)
            end
            else begin
                repeat (30) @(posedge hello_top.clk);          // wait for the LEDS to be written
                t = cpu_trans::type_id::create("t");
                t.act_leds = hello_top.led;
                ap.write(t);
            end
        end
    endtask : run_phase
endclass : cpu_monitor