from convert import AssemblyConverter as AC

# Instantiate the assembler (standard binary output)
convert = AC(output_mode='f', nibble_mode=False, hex_mode=False)

# Convert the provided factorial.s into program.txt
convert("factorial.s", "program.txt")