LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

-- MEM Stage
--   1. Read data memory for lw
--   2. Write data memory for sw
--   3. Pass through ALU result for all other instructions

ENTITY mem_stage IS
    PORT (
        clk : IN STD_LOGIC;
        rst : IN STD_LOGIC;

        -- From EX/MEM pipeline register
        alu_result : IN STD_LOGIC_VECTOR(31 DOWNTO 0); -- address for lw/sw, result for others
        rs2_data   : IN STD_LOGIC_VECTOR(31 DOWNTO 0); -- store data for sw
        rd_addr    : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        opcode     : IN STD_LOGIC_VECTOR(6 DOWNTO 0);

        -- Testbench dump port (to write to memory.txt)
        dmem_dump_addr : IN  INTEGER RANGE 0 TO 8191;
        dmem_dump_data : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- Outputs to MEM/WB pipeline register
        alu_result_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        load_data_out  : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        rd_addr_out    : OUT STD_LOGIC_VECTOR(4 DOWNTO 0);
        opcode_out     : OUT STD_LOGIC_VECTOR(6 DOWNTO 0)
    );
END mem_stage;

ARCHITECTURE Behavioral OF mem_stage IS

    SIGNAL addr : INTEGER RANGE 0 TO 8191;
    SIGNAL final_addr    : INTEGER RANGE 0 TO 8191;
    SIGNAL mem_write  : STD_LOGIC;
    SIGNAL mem_data_internal : STD_LOGIC_VECTOR(31 DOWNTO 0);
BEGIN
    -- set mem_write flag when "sw" instruction
    mem_write <= '1' WHEN opcode = "0100011" ELSE '0';
    -- compute address
    addr <= to_integer(unsigned(alu_result(14 DOWNTO 2)));
    
    final_addr <= addr WHEN (opcode = "0000011" OR opcode = "0100011") ELSE dmem_dump_addr; -- defines actual mem_address, depending on if its in "dump" mode or cpu mode

    data_mem : ENTITY work.memory
        GENERIC MAP (
            ram_size => 8192 -- data mem has 8192 lines (32768 / 4)
        )
        PORT MAP (
            clock       => clk,
            writedata   => rs2_data,
            address     => final_addr,
            memwrite    => mem_write,
            memread     => '1',
            readdata    => mem_data_internal,
            waitrequest => OPEN
        );
    -- Outputs
    alu_result_out <= alu_result;
    rd_addr_out    <= rd_addr;
    opcode_out     <= opcode;
    load_data_out  <= mem_data_internal;
    
    -- Testbench dump
    dmem_dump_data <= mem_data_internal;

END Behavioral;