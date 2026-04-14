addi x1, x0, 5    # x1 = 5
add  x2, x1, x1   # HAZARD: x1 is needed, but Addi is only in the EX stage!
stop: j stop