LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;
USE STD.TEXTIO.ALL;
USE IEEE.STD_LOGIC_TEXTIO.ALL;

-- Testbench: loads program.txt, runs 10000 cycles, writes memory.txt and register_file.txt

ENTITY testbench IS
END testbench;

ARCHITECTURE Behavioral OF testbench IS

    CONSTANT CLK_PERIOD : TIME := 1 ns; -- 1 GHz clock

    SIGNAL clk : STD_LOGIC := '0';
    SIGNAL rst : STD_LOGIC := '1';

    SIGNAL instr : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL pc : STD_LOGIC_VECTOR(31 DOWNTO 0);

    -- Instruction memory load signals
    SIGNAL imem_writedata : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL imem_address : INTEGER RANGE 0 TO 1023 := 0;
    SIGNAL imem_memwrite : STD_LOGIC := '0';

    -- Data memory dump signals
    SIGNAL dmem_dump_addr : INTEGER RANGE 0 TO 8191 := 0; --8192 words in mem
    SIGNAL dmem_dump_data : STD_LOGIC_VECTOR(31 DOWNTO 0); -- all data access is word-long

    -- Register file dump signals
    SIGNAL reg_dump_addr : STD_LOGIC_VECTOR(4 DOWNTO 0) := (OTHERS => '0');
    SIGNAL reg_dump_data : STD_LOGIC_VECTOR(31 DOWNTO 0);

BEGIN
    clk_process : PROCESS
    BEGIN
        clk <= '0';
        WAIT FOR CLK_PERIOD / 2;
        clk <= '1';
        WAIT FOR CLK_PERIOD / 2;
    END PROCESS;

    -- CPU instantiation
    uut : ENTITY work.cpu
        PORT MAP(
            clk => clk,
            rst => rst,
            imem_writedata => imem_writedata,
            imem_address => imem_address,
            imem_memwrite => imem_memwrite,
            dmem_dump_addr => dmem_dump_addr,
            dmem_dump_data => dmem_dump_data,
            reg_dump_addr => reg_dump_addr,
            reg_dump_data => reg_dump_data,
            instr_out => instr,
            pc_out => pc
        );

    -- Main process
    PROCESS
        -- Input file
        FILE program_file : text OPEN read_mode IS "program.txt";
        VARIABLE line_var : line;
        VARIABLE instr_bits : STD_LOGIC_VECTOR(31 DOWNTO 0);
        VARIABLE word_count : INTEGER := 0;

        -- Output files
        FILE mem_file : text OPEN write_mode IS "memory.txt";
        FILE reg_file : text OPEN write_mode IS "register_file.txt";
        VARIABLE out_line : line;
        VARIABLE word_val : STD_LOGIC_VECTOR(31 DOWNTO 0);
    BEGIN
        -- raise reset while loading program
        rst <= '1';

        WHILE NOT endfile(program_file) LOOP --read each instruction as a complete word
            readline(program_file, line_var);
            read(line_var, instr_bits);

            imem_address  <= word_count; 
            imem_writedata <= instr_bits;
            imem_memwrite <= '1';

            WAIT FOR CLK_PERIOD;
            word_count := word_count + 1; --word count goes up to 1023
        END LOOP;

        -- Stop writing, settle
        imem_memwrite <= '0';
        WAIT FOR CLK_PERIOD;

        -- Release reset, CPU starts executing from PC = 0
        rst <= '0';

        -- Run for 10000 clock cycles
        WAIT FOR 10000 * CLK_PERIOD;

        -- write to register_file.txt
        FOR i IN 0 TO 31 LOOP
            reg_dump_addr <= STD_LOGIC_VECTOR(to_unsigned(i, 5));
            WAIT FOR CLK_PERIOD; 
            write(out_line, reg_dump_data);
            writeline(reg_file, out_line);
        END LOOP;

        -- Write memory.txt (8192 lines, one 32-bit word each)
        FOR i IN 0 TO 8191 LOOP
            dmem_dump_addr <= i; -- 0-8191 addr
            WAIT FOR CLK_PERIOD;

            word_val := dmem_dump_data;
            write(out_line, word_val);
            writeline(mem_file, out_line);
        END LOOP;

        REPORT "Simulation complete. Output files written.";
        WAIT;
    END PROCESS;

END Behavioral;
