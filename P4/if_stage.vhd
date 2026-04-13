LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

-- IF Stage
--   1. Maintain PC
--   2. Compute PC+4 (NPC) + also has mux to to determine next
--   3. fetch instruction at PC from instruction memory

ENTITY if_stage IS
    PORT (
        clk : IN STD_LOGIC;
        rst : IN STD_LOGIC;
        stall : IN STD_LOGIC; -- hold PC when hazard detected

        -- Branch control (driven by EX stage, added later)
        branch_taken : IN STD_LOGIC;
        branch_target : IN STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- Instruction memory load interface (testbench)
        imem_writedata : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        imem_address : IN INTEGER RANGE 0 TO 1023;
        imem_memwrite : IN STD_LOGIC;

        -- Outputs (go into IF/ID pipeline register in cpu.vhd)
        pc_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        npc_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        instr_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0)
    );
END if_stage;

ARCHITECTURE Behavioral OF if_stage IS

    SIGNAL pc : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL word_addr : INTEGER RANGE 0 TO 1023;
    SIGNAL selected_addr : INTEGER RANGE 0 TO 1023;
    SIGNAL pc_next : STD_LOGIC_VECTOR(31 DOWNTO 0);

BEGIN
    PROCESS (clk, rst)
    BEGIN
        IF rst = '1' THEN
            pc <= (OTHERS => '0');
        ELSIF rising_edge(clk) THEN
            IF stall = '0' THEN
                pc <= pc_next;
            END IF;
        END IF;
    END PROCESS;

    -- Next PC: "branch target", taken from ex/mem stage or PC+4.
    pc_next <= branch_target WHEN branch_taken = '1' ELSE
        STD_LOGIC_VECTOR(unsigned(pc) + 4);

    -- addr calculated by PC/4 (execution begins at address 0x0 in mem)
    word_addr <= to_integer(unsigned(pc(11 DOWNTO 2)));
    selected_addr <= imem_address WHEN imem_memwrite = '1' ELSE word_addr;
    -- ==========================
    -- Instruction memory
    -- ==========================
    imem : ENTITY work.memory
    GENERIC MAP (
            ram_size => 1024 -- Max 1024 instructions 
        )
        PORT MAP(
            clock       => clk,
            writedata   => imem_writedata,
            address     => selected_addr, -- used by testbench during load
            memwrite    => imem_memwrite,
            memread     => '1', -- Always reading for IF stage
            readdata    => instr_out,
            waitrequest => OPEN
        );
    pc_out <= pc;
    npc_out <= STD_LOGIC_VECTOR(unsigned(pc) + 4);

END Behavioral;