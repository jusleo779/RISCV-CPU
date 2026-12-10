class cpu_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(cpu_scoreboard)

    uvm_tlm_analysis_fifo #(cpu_trans) exp_fifo;   // inbox for the driver's copy (expected)
    uvm_tlm_analysis_fifo #(cpu_trans) act_fifo;   // inbox for the monitor's snapshot (actual)

    function new(string name = "cpu_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        exp_fifo = new("exp_fifo", this);
        act_fifo = new("act_fifo", this);
    endfunction : new

    int countP = 0;
    int countF = 0;
    task run_phase(uvm_phase phase);
        cpu_trans exp, act;
        forever begin
            exp_fifo.get(exp);                                      // waits until the driver has sent one
            act_fifo.get(act);                                      // waits until the monitor has sent one
            if (act.act_regs[exp.exp_idx] == exp.exp_val) begin
                countP += 1;
                `uvm_info("PASS", $sformatf("x%0d = %h, expected %h", exp.exp_idx, act.act_regs[exp.exp_idx], exp.exp_val), UVM_LOW)
            end else begin
                countF += 1;
                `uvm_error("FAIL", $sformatf("x%0d = %h, expected %h", exp.exp_idx, act.act_regs[exp.exp_idx], exp.exp_val))
            end
        end
    endtask : run_phase

    function void report_phase(uvm_phase phase);
        if (countP + countF == 0)begin
            `uvm_error("COUNT", "no checks ran: monitor or scoreboard never got a pair")
        end else begin
            `uvm_info("COUNT", $sformatf("PASS COUNT: %0d, FAILED COUNT: %0d", countP, countF), UVM_LOW)
        end
    endfunction : report_phase
endclass : cpu_scoreboard