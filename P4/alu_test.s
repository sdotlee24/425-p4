# alu_test.s
addi x1, x0, -5       # Load negative 5 into x1
addi x2, x0, 10       # Load 10 into x2

# Test Memory
sw   x2, 4(x0)        # Store 10 at memory address 4
lw   x3, 4(x0)        # Load it back into x3 (x3 should equal 10)

# Test Shifts
slli x4, x2, 1        # Shift 10 left by 1 (x4 should equal 20)

# Test Logic
xori x5, x2, 15       # 10 XOR 15 (x5 should equal 5)

stop: j stop # x3 is 10, x4 is 20, and x5 is 5 at the end of this program