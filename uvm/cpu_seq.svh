class cpu_seq extends uvm_sequence #(cpu_trans);
    `uvm_object_utils(cpu_seq)

    function new(string name = "cpu_seq");
        super.new(name);
    endfunction : new

    task body();
        string files[] = '{"I-add-00.hex", "I-sub-00.hex", "I-addi-00.hex"}; // '{...} is an assignment pattern that fills the array
        for (int i = 0; i < files.size(); i++)begin
            req = cpu_trans::type_id::create("req"); // make a new blank form
            start_item(req);                          // ask the sequencer for a turn
                req.hex_dir = "../arch-test/hex/";
                req.test_file = files[i];
                req.kind = ARCH;
                req.switches = 4'b0000;
                req.exp_idx = 1;  
                req.exp_val = 32'd123456789;
                req.act_leds = 4'b0000;   
            finish_item(req);                         // hand it over; waits until the driver calls item_done
        end    
    endtask : body
    

endclass : cpu_seq