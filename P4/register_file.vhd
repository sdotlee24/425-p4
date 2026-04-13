LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;
-- =========== Register File ========
-- x0 permanently set to 0.
-- implements write-before-read .

ENTITY register_file IS
    PORT (
        clk : IN STD_LOGIC;
        rst : IN STD_LOGIC;

        -- rs1
        rs1_addr : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        rs1_data : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- rs2
        rs2_addr : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        rs2_data : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- rd, driven by WB stage
        rd_addr : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        rd_data : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        rd_write : IN STD_LOGIC;

        -- Dump port (testbench reads registers)
        dump_addr : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        dump_data : OUT STD_LOGIC_VECTOR(31 DOWNTO 0)
    );
END register_file;

ARCHITECTURE Behavioral OF register_file IS

    TYPE reg_array IS ARRAY(0 TO 31) OF STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL regs : reg_array := (OTHERS => (OTHERS => '0'));

BEGIN

    -- write to non-zero register on rising clk edge + write flag set.
    PROCESS (clk, rst)
    BEGIN
        IF rst = '1' THEN
            regs <= (OTHERS => (OTHERS => '0'));
        ELSIF rising_edge(clk) THEN
            IF rd_write = '1' AND rd_addr /= "00000" THEN
                regs(to_integer(unsigned(rd_addr))) <= rd_data;
            END IF;
        END IF;
    END PROCESS;

    -- ==========================
    -- Asynchronous reads + write-before-read forwarding
    -- 1. If WB is writing the same register ID is reading, we forward this data to the input (rs1, rs2) registers so that they dont need to wait.
    -- 2. Make sure x0 always returns 0
    -- ==========================
    rs1_data <= (OTHERS => '0') WHEN rs1_addr = "00000"
        ELSE rd_data WHEN (rd_write = '1' AND rd_addr = rs1_addr) -- we forward the write data to the read instruction
        ELSE regs(to_integer(unsigned(rs1_addr)));

    rs2_data <= (OTHERS => '0') WHEN rs2_addr = "00000"
        ELSE rd_data WHEN (rd_write = '1' AND rd_addr = rs2_addr) -- we forward the write data to the read instruction
        ELSE regs(to_integer(unsigned(rs2_addr)));

    -- for register_file output file
    dump_data <= (OTHERS => '0') WHEN dump_addr = "00000"
        ELSE
        regs(to_integer(unsigned(dump_addr)));

END Behavioral;