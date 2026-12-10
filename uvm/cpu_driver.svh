class cpu_driver extends uvm_driver #(cpu_trans);
    `uvm_component_utils(cpu_driver)

    function new (string name = "cpu_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new


endclass : cpu_driver
