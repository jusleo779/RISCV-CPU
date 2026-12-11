typedef enum {ARCH, RAND_SW} test_ekind;
class cpu_trans extends uvm_sequence_item; //transaction class
    `uvm_object_utils(cpu_trans)

    //holds the stimulus + expected values (sequence) and the actual values (monitor)
    string hex_dir;
    string test_file;
    rand logic [3:0] switches;
    test_ekind kind;
    int          exp_idx;   // which register to check
    logic [31:0] exp_val;   // what it should be
    logic [31:0] act_regs [0:31];   // filled by the monitor: what the CPU actually had
    logic [3:0] act_leds;

    function new(string name = "cpu_trans");
        super.new(name);
    endfunction : new
    
endclass : cpu_trans

typedef uvm_sequencer #(cpu_trans) cpu_sequencer; //passes transactions from the sequence to the driver

