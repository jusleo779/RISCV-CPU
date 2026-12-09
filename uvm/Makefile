UVM_FLAGS = -Wno-fatal --binary -j $$(nproc) --timescale 1ns/1ps --top-module hello_top +incdir+$$UVM_HOME +define+UVM_NO_DPI +incdir+$$(pwd)

uvm-hello:
	verilator $(UVM_FLAGS) $$UVM_HOME/uvm_pkg.sv $$(pwd)/hello_top.sv
	./obj_dir/Vhello_top +UVM_TESTNAME=hello_test | tee hello.log

clean:
	rm -rf obj_dir *.log