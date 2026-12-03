#!/usr/bin/env bash
# Assemble a CPU program, run the CPU testbench, and open its VCD in GTKWave.
# Usage: ./run_cpu_waveforms.sh [assembly-file]

set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
program_file="${1:-tb/test_assembly.txt}"

if [[ ! -f "$project_dir/$program_file" ]]; then
    echo "Assembly file not found: $program_file" >&2
    echo "Usage: $0 [assembly-file]" >&2
    exit 2
fi

temporary_dir="$(mktemp -d "${TMPDIR:-/tmp}/mips-cpu-sim.XXXXXX")"
trap 'rm -rf "$temporary_dir"' EXIT

cd "$project_dir"

echo "Assembling $program_file..."
c++ -std=c++17 -Wall -Wextra -Werror tools/assembler.cpp \
    -o "$temporary_dir/assembler"
"$temporary_dir/assembler" "$program_file" tb/cpu_program.mem

echo "Compiling CPU testbench..."
iverilog -g2012 -s cpu_top_tb -o "$temporary_dir/cpu_top_tb.vvp" \
    src/cpu_top.sv src/mips_alu.sv src/regfile.sv src/instruction_buffer.sv \
    src/if_id_reg.sv src/id_ex_reg.sv src/ex_wb_reg.sv src/data_forward.sv \
    src/forward_muxes.sv tb/cpu_top_tb.sv

echo "Running simulation..."
set +e
vvp "$temporary_dir/cpu_top_tb.vvp"
simulation_status=$?
set -e

if [[ -f tb/cpu_top.vcd && "${OPEN_GTKWAVE:-1}" == "1" ]]; then
    echo "Opening tb/cpu_top.vcd in GTKWave..."
    gtkwave tb/cpu_top.vcd tb/cpu_top.gtkw >/dev/null 2>&1 &
elif [[ -f tb/cpu_top.vcd ]]; then
    echo "Created tb/cpu_top.vcd."
else
    echo "Simulation did not create tb/cpu_top.vcd." >&2
fi

exit "$simulation_status"
