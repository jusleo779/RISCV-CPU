class cpu_trans extends uvm_sequence_item; //transaction class
    `uvm_object_utils(cpu_trans)

    //the transaction only holds the values from the sequence (lists of which programs with which values)
    string hex_dir;
    string test_file;
    logic [3:0] switches;
    int          exp_idx;   // which register to check
    logic [31:0] exp_val;   // what it should be

    function new(string name = "cpu_trans");
        super.new(name);
    endfunction : new
    
endclass : cpu_trans

typedef uvm_sequencer #(cpu_trans) cpu_sequencer; //passes transactions from the sequence to the driver