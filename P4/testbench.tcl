# ECSE 425 - Pipelined Processor Testbench

quit -sim

vmap -del work
vlib work
vmap work work

vcom memory.vhd
vcom register_file.vhd
vcom if_stage.vhd
vcom id_stage.vhd
vcom ex_stage.vhd
vcom mem_stage.vhd
vcom cpu.vhd
vcom testbench.vhd

# Start simulation
vsim work.testbench

add wave *

# IF/ID pipeline register
add wave /testbench/uut/ifid_pc
add wave /testbench/uut/ifid_npc
add wave /testbench/uut/ifid_instr

# ID stage
add wave /testbench/uut/ID_STAGE/opcode
add wave /testbench/uut/ID_STAGE/imm_out

# ID/EX pipeline register
add wave /testbench/uut/idex_opcode
add wave /testbench/uut/idex_rd_addr
add wave /testbench/uut/idex_rs1_data
add wave /testbench/uut/idex_rs2_data
add wave /testbench/uut/idex_imm
add wave /testbench/uut/idex_pc

# EX/MEM pipeline register
add wave /testbench/uut/exmem_alu_result
add wave /testbench/uut/exmem_rd_addr
add wave /testbench/uut/exmem_opcode
add wave /testbench/uut/exmem_branch_taken
add wave /testbench/uut/exmem_branch_target

# MEM/WB pipeline register
add wave /testbench/uut/memwb_alu_result
add wave /testbench/uut/memwb_load_data
add wave /testbench/uut/memwb_rd_addr
add wave /testbench/uut/memwb_opcode

# WB signals
add wave /testbench/uut/wb_rd_write
add wave /testbench/uut/wb_rd_addr
add wave /testbench/uut/wb_rd_data

add wave /testbench/uut/stall
add wave /testbench/uut/flush

run 200000 ns
