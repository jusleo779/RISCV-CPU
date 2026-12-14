# UVM Testbench

The UVM flow runs 3 arch-tests and 100 random switch tests on `test_compute`, checked by a scoreboard (x1 signature for the arch tests, a reference model for the random tests) and one assertion, with a covergroup measuring which switch values were tested. 

UVM (Universal Verification Methodology) is a SystemVerilog class library and methodology for building testbenches for digital designs. This flow compiles and runs the testbench using Verilator 5.055 (devel), `z3` to solve `randomize()` and base UVM classes provided by Accellera UVM 1800.2-2020.3.1.

## Results
| Results (Dec 11, 2026, commit `92bf0c0`)| 
| --- |
| PASSED: 103 (3 arch + 100 random)|
| FAILED: 0 |
| Switch coverage: 100% |
| SVA: 0 errors |

## How it checks
```mermaid
flowchart LR
    subgraph TEST["hello_test: builds, connects, starts"]
        SEQ["cpu_seq<br/>3 arch tests<br/>kind = ARCH"]
        RSEQ["cpu_rand_seq<br/>100 tickets, randomize() switches<br/>kind = RAND_SW"]
        SQR["cpu_sequencer"]
        DRV["cpu_driver<br/>reset, DEADBEEF fill, load hex,<br/>set switches + rand_mode, release,<br/>wait for halt (ARCH) or 32 cycles (RAND_SW)"]
        MON["cpu_monitor<br/>ARCH: snapshot 32 registers<br/>RAND_SW: read LEDs"]
        SCB["cpu_scoreboard<br/>ARCH: x1 == 123456789<br/>RAND_SW: LEDs == predict_leds(switches)<br/>covergroup: 16 switch values"]
    end

    subgraph TOP["hello_top module"]
        DUT["cpu_top (DUT)"]
        SVA["SVA: reset high → halt low<br/>on the next clock edge"]
    end

    RPT["UVM Report Summary<br/>PASS/FAIL count, coverage %, UVM_ERROR"]

    SEQ -->|"cpu_trans tickets"| SQR
    RSEQ -->|"cpu_trans tickets"| SQR
    SQR -->|"cpu_trans (get_next_item)"| DRV
    DRV -->|"pins + backdoor loads"| DUT
    DRV -->|"expected cpu_trans: ap → exp_fifo"| SCB
    DUT -->|"halted, LEDs, registers"| MON
    MON -->|"actual cpu_trans: ap → act_fifo"| SCB
    DUT -.->|"reset, halted"| SVA
    SCB --> RPT
    SVA -->|uvm_error| RPT
```

### Top Module
The top module holds the hardware description that runs all of the UVM in simulation. This module calls all the header files using `` `include `` to run the UVM test. This module sets up the `clk` and declares `rand_mode`, a flag the driver sets for each ticket so the monitor knows whether an `ARCH` or `RAND_SW` program is running. It connects the cpu module(`dut`) and sets the address bit size to 18 in the testbench, and then calls `run_test()`. It also includes an assertion that checks for high reset at a clock edge and halted being set to 0 at the next edge after.  

### Test Class
The test class is the top of the UVM component tree that runs all of the processes in the UVM testbenches. It starts by creating the components: sequencer, driver, monitor, scoreboard. It connects the sequencer to the driver's port, the driver's expected value to the scoreboard, and monitor's actual value to the scoreboard. Then it raises an objection, runs both sequences, and drops it. 

### Transaction Class 
The transaction class extends the `uvm_sequence_item` class and defines the fields of the tickets (the different versions of test programs). This includes the hex file, the folder directory, the switch inputs, which type of test: `ARCH` or `RAND_SW`, registers, leds, etc. 

### Sequencer
`cpu_sequencer` is a typedef (a short name) for UVM's built-in `uvm_sequencer #(cpu_trans)`, declared after `endclass` in `cpu_trans.svh`. The sequencer passes the transaction tickets from the sequence class to the driver class.

### Sequence Class
The sequence class extends the `uvm_sequence #(cpu_trans)` class, which sets the input values for the test program's tickets. There are two types of sequence classes: `cpu_seq` and `cpu_rand_seq`. 

- `cpu_seq` is used for arch-test and sets the input values and the expected result for the register `x1 = 123456789`
- `cpu_rand_seq` is used for the `test_compute`, which sends a randomized switch value in the ticket and scoreboard has a function `predict_leds` that converts the input switches into the expected values.

### Driver Class
The driver class extends the `uvm_driver #(cpu_trans)` class and runs the test programs. It starts by receiving the transaction ticket from the sequencer and sends the expected value to the scoreboard. Then the driver starts the reset before the program starts, where the driver backdoors: the registers and data memory by setting it to a sentinel value `0xDEADBEEF`, reads the hex files into `imem` and `dmem`, and sets the switch values and the program mode in `hello_top`(the top file). After reset finishes, it will choose the current type of test it's using and will wait a specific amount of cycles or for `halted = 1` before finishing the item.  

### Monitor Class
The monitor class extends the `uvm_monitor` class and waits for the final led or register outputs depending on the program. If the program is running random switches, it will wait 30 cycles before saving the final led outputs. If the program runs the arch-test it will wait for the halted signal and 10 drain cycles before capturing the registers. Both tests send the final values to the scoreboard.

### Scoreboard Class
The scoreboard class extends the `uvm_scoreboard` class and is the checking class that compares the expected values to the actual values after calculations. The random switches for `test_compute` test uses a function that calculates the expected values based on the FPGA led output chart. Based on the final check, it will output the switch values and expected and actual led outputs. Additionally, there is a `covergroup` that measures which of the 16 switch values were tested. The arch-test depends on the final register being `x1 = 123456789`. When a failing test occurs, an error `` `uvm_error `` is counted in the UVM report. At the end, `report_phase` raises an error if no check ran at all (guarding against a silent pass), then prints the PASS/FAIL counts and the coverage.


## Proof the checks can fail
| Experiment | What Broke | Prediction | Result |
| --- | --- | --- | --- |
| ADD break | Broke ALU operand b + 1 for R-type in `cpu_top` | arch FAIL. x1 ≠ 123456789 | `[FAIL] x1 = 00006f58` at ≈4,519 cycles (= tb_arch)|
| BLT-as-BLTU | removed `$signed` in BLT case | random tests with 0xxx inputs fail, LEDs = switches; BLTU reads negative d (e.g. −5 = 0xFFFFFFFB) as a large unsigned number, so the branch is never taken |  `PASS 49, FAILED 54`; all 54 failures had 0xxx inputs; the 3 arch tests still passed (they don't use BLT) |
| Assertion flipped | `!halt` -> `halt` | 3 (rising edges with reset high) + 102 (# of tickets not including the starting ticket) x 2 (cycles of reset) = 207 errors  | exactly 207 `[SVA]` |
| Coverage | 5 tests instead of 100 | 4/16 values  = 25% | 25.0% |

## Structure
```
  cpu_driver.svh            runs the specified test based on the sequence inputs
  cpu_monitor.svh           waits for program to finish and saves the outputs of leds and registers 
  cpu_rand_seq.svh          sets up the ticket for random switches
  cpu_seq.svh               sets up the ticket for arch-tests
  cpu_scoreboard.svh        compares actual value outputs and expected value outputs and reports the results
  cpu_trans.svh             defines the fields of the tickets and holds the cpu_sequencer typedef 
  hello_test.svh            top of UVM component tree and runs the processes
  hello_top.sv              top module that runs all the UVM simulation
  Makefile                  UVM file compile and simulation commands
```

## How to run

### Requirements
- **Verilator 5.055 (devel)**, built from source, with `z3` installed (Verilator uses it to solve `randomize()`)
- **Accellera UVM library 1800.2-2020.3.1**, downloaded from Accellera and unpacked
```bash
# Verilator (5.055 devel, commit 82c73ad5a)
    cd ~/projects
    git clone https://github.com/verilator/verilator
    cd verilator
    git checkout 82c73ad5a
    autoconf
    ./configure
    make -j $(nproc)

# Accellera UVM 1800.2-2020.3.1
    cd ~/projects
    wget https://www.accellera.org/images/downloads/standards/uvm/UVM-1800.2-2020.3.1.tar.gz
    tar -xvzf UVM-1800.2-2020.3.1.tar.gz
```

- Set up both tools in your environment. Run these once; they add two lines to `~/.bashrc` so every new terminal can find Verilator and UVM (the paths are where I installed them; change them to yours):
  ```bash
  echo 'export PATH=$HOME/projects/verilator/bin:$PATH' >> ~/.bashrc
  echo 'export UVM_HOME=$HOME/projects/1800.2-2020.3.1/src' >> ~/.bashrc
  source ~/.bashrc
  ```
  Running them again adds duplicate lines, so check with `tail -2 ~/.bashrc` first if you're not sure.
  

- The arch-test hex files in `arch-test/hex/`, generated by `arch-test/run_arch.sh` (see [arch-test documentation](../arch-test/README.md)). They are not stored in the repo.

### Build and run
From the `uvm/` folder:
```bash
make uvm-hello
```
This compiles the testbench and the RTL with Verilator (about 60 s), runs `hello_test`, and saves the output to `hello.log`.

To run again without rebuilding:
```bash
./obj_dir/Vhello_top +UVM_TESTNAME=hello_test
```

### What a clean run looks like
```
[COUNT] PASS COUNT: 103, FAILED COUNT: 0
[COV] SW coverage: 100.0%
UVM_ERROR :    0
UVM_FATAL :    0
```
No `[SVA]` lines should appear. Two `UVM_WARNING`s are expected (`NO_DPI_USED`, `NO_VISIT_CHECK`): the testbench is built with `UVM_NO_DPI`.

Quick check:
```bash
grep -E "COUNT|COV|SVA|UVM_(ERROR|FATAL) :" hello.log
```

### Options
- `+UVM_VERBOSITY=UVM_HIGH`: also prints the monitor's debug messages
- `+verilator+seed+<N>`: different random switch values (default seed is fixed, so every run repeats the same 100 values). Not yet tested.

## Limitations

- **Small test set:** 3 of the 39 arch tests (`I-add-00`, `I-sub-00`, `I-addi-00`) and one random program (`test_compute`). Adding more arch tests is just a longer file list in `cpu_seq`.
- **Arch tests check only the verdict:** the scoreboard compares x1 with the pass signature (123456789). The program checks itself, so a failure shows *that* something broke, not *which* instruction.
- **No per-instruction reference model:** results are compared at the end of each program, not instruction by instruction (e.g. against Spike).
- **One assertion, one covergroup:** the assertion checks only the reset → `halted` rule, and coverage measures only which of the 16 switch values were used, not instructions, hazards or forwarding paths.
- **Fixed random seed:** every run uses the same 100 switch values. `+verilator+seed+<N>` should change them, but it is untested.
- **End of program depends on `halted`:** arch programs end when `ecall`/`ebreak` sets `halted`. Adding traps would change that, and the driver, monitor and assertion would need updating.
- **Direct signal access:** components reach CPU signals through hierarchical paths (`hello_top.dut...`) and a `rand_mode` flag instead of a SystemVerilog interface, which ties the testbench to this top module.
- **Two-state simulation:** Verilator has no X values, so an unwritten register can't show up as X. The testbench fills registers and data memory with `0xDEADBEEF` before every program so such reads stand out.