# Arch-Test

All 39 RV32I tests pass (Nov 26, 2026, commit `669a905`)
Not covered: ecall, ebreak, misaligned access.

The CPU passes the arch-test suite (ACTs, Architectural Certification Tests) from RISC-V International, run with the ACT4 framework and ported to this core in `arch-test/`.

ACT4 checks itself by first doing the instruction under test, then a load of the right answer. The right answer was computed by Sail, the reference model, when the test was built, and stored in the program's data before it ran. We then compare if both are equal to each other using `beq`. If the check passes it skips `jal` and two `.word`s and continues to the next check. If it fails it will jump to the failure code, which reads the two `.word`s: the address of the check it failed on and a pointer to a description of the failed test.

We know if the test passed for real by purposefully breaking the CPU to check for failure. When a test is unable to fail, it can cause a false pass. For example, breaking `sltu` and `sltiu` by changing the comparison to `a < (b + 5)` caused exactly the 2 predicted failures (`I-sltu-00`, `I-sltiu-00`); the other 37 still passed. The second check (done for `I-add-00`) we need to do is comparing the amount of checks in the program compared to my run's amount of skipped checks. 392 checks in the program, 392 skipped in the run. When we see the skips and checks are the same we know every check ran and passed. For `I-add-00`, we also compared to our predictions by calculating and comparing the cycle count of the answer. When our predictions were different, we had to check the program for skipped test cases.


```bash
# 0. Get the same version of the test suite used here
git clone https://github.com/riscv-non-isa/riscv-arch-test.git -b act4 ~/projects/riscv-arch-test
git -C ~/projects/riscv-arch-test checkout <hash>
```

```bash
# 1. Build the 39 ELFs (needs riscv-arch-test cloned to ~/projects, plus Sail and the RISC-V toolchain)
cd ~/projects/riscv-arch-test
make CONFIG_FILES=~/projects/riscv-cpu/arch-test/picorv32-rv32imc/test_config.yaml EXTENSIONS=I DEBUG=True WORKDIR=~/projects/riscv-cpu/arch-test/work

# 2. Run all 39 (from the riscv-cpu repo root)
cd ~/projects/riscv-cpu
chmod +x arch-test/run_arch.sh   # once
./arch-test/run_arch.sh
```