class cpu_rand_seq extends uvm_sequence #(cpu_trans);
    `uvm_object_utils(cpu_rand_seq)

    function new (string name = "cpu_rand_seq");
        super.new(name);
    endfunction : new

    task body();
        string file = "test_compute.hex";
        for (int i = 0; i < 100; i++)begin
            req = cpu_trans::type_id::create("req");
            start_item(req);
                req.hex_dir = "../selftest/";
                req.test_file = file;
                req.kind = RAND_SW;
                if (!req.randomize())   //randomizes all the values with keyword "rand" in this case only switches
                    `uvm_error("RAND", "randomize failed") // if it failed to randomize than call error
                `uvm_info("RAND", $sformatf("switches = %b", req.switches), UVM_LOW)
            finish_item(req);

        end
    endtask : body

endclass : cpu_rand_seq