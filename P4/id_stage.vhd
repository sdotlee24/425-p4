LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

-- ID Stage - Decode instruction fields and sign extend if needed

ENTITY id_stage IS
    PORT (
        clk : IN STD_LOGIC;
        rst : IN STD_LOGIC;

        -- From IF/ID pipeline register
        instr_in : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        npc_in : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        pc_in : IN STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- WB writeback port (feeds register file write)
        rd_addr : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        rd_data : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        rd_write : IN STD_LOGIC;

        -- Outputs (go into ID/EX pipeline register in cpu.vhd)
        rs1_data_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        rs2_data_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        imm_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        rs1_addr_out : OUT STD_LOGIC_VECTOR(4 DOWNTO 0);
        rs2_addr_out : OUT STD_LOGIC_VECTOR(4 DOWNTO 0);
        rd_addr_out : OUT STD_LOGIC_VECTOR(4 DOWNTO 0);
        funct3_out : OUT STD_LOGIC_VECTOR(2 DOWNTO 0);
        funct7_out : OUT STD_LOGIC_VECTOR(6 DOWNTO 0);
        opcode_out : OUT STD_LOGIC_VECTOR(6 DOWNTO 0);
        npc_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        pc_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- Register file dump port (testbench reads)
        reg_dump_addr : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        reg_dump_data : OUT STD_LOGIC_VECTOR(31 DOWNTO 0)
    );
END id_stage;

ARCHITECTURE Behavioral OF id_stage IS

    -- Instruction fields
    SIGNAL opcode : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL rd : STD_LOGIC_VECTOR(4 DOWNTO 0);
    SIGNAL funct3 : STD_LOGIC_VECTOR(2 DOWNTO 0);
    SIGNAL rs1 : STD_LOGIC_VECTOR(4 DOWNTO 0);
    SIGNAL rs2 : STD_LOGIC_VECTOR(4 DOWNTO 0);
    SIGNAL funct7 : STD_LOGIC_VECTOR(6 DOWNTO 0);

    -- Register file outputs
    SIGNAL rs1_data : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL rs2_data : STD_LOGIC_VECTOR(31 DOWNTO 0);

    -- Immediate
    SIGNAL imm : STD_LOGIC_VECTOR(31 DOWNTO 0);

BEGIN
    -- default instruction extraction (R-type)
    opcode <= instr_in(6 DOWNTO 0);
    rd <= instr_in(11 DOWNTO 7);
    funct3 <= instr_in(14 DOWNTO 12);
    rs1 <= instr_in(19 DOWNTO 15);
    rs2 <= instr_in(24 DOWNTO 20);
    funct7 <= instr_in(31 DOWNTO 25);

    -- register file instantiate
    regfile : ENTITY work.register_file
        PORT MAP(
            clk => clk,
            rst => rst,
            rs1_addr => rs1,
            rs1_data => rs1_data,
            rs2_addr => rs2,
            rs2_data => rs2_data,
            rd_addr => rd_addr,
            rd_data => rd_data,
            rd_write => rd_write,
            dump_addr => reg_dump_addr,
            dump_data => reg_dump_data
        );

    PROCESS (opcode, funct3, instr_in)
    BEGIN
        CASE opcode IS
            WHEN "0010011" => -- I-type arithmetic
                imm <= (31 DOWNTO 12 => instr_in(31)) & instr_in(31 DOWNTO 20);

            WHEN "0000011" => -- I-type loads
                imm <= (31 DOWNTO 12 => instr_in(31)) & instr_in(31 DOWNTO 20);

            WHEN "1100111" => -- jalr: sign-extend
                imm <= (31 DOWNTO 12 => instr_in(31)) & instr_in(31 DOWNTO 20);

            WHEN "0100011" => -- S-type (sign extended)
                imm <= (31 DOWNTO 12 => instr_in(31)) & instr_in(31 DOWNTO 25) & instr_in(11 DOWNTO 7);

            WHEN "1100011" => -- B-type: sign-extend 
                imm <= (31 DOWNTO 13 => instr_in(31)) & instr_in(31) & instr_in(7) & instr_in(30 DOWNTO 25) & instr_in(11 DOWNTO 8) & '0';

            WHEN "0110111" | "0010111" => -- U-type: (immediates take (31 downto 12), instead of lower bits
                imm <= instr_in(31 DOWNTO 12) & (11 DOWNTO 0 => '0');

            WHEN "1101111" => -- JAL imm = {instr[31], instr[19:12], instr[20], instr[30:21], 0}
                imm <= (31 DOWNTO 21 => instr_in(31)) & instr_in(31) & instr_in(19 DOWNTO 12) & instr_in(20) & instr_in(30 DOWNTO 21) & '0';

            WHEN OTHERS =>
                imm <= (OTHERS => '0');

        END CASE;
    END PROCESS;

    -- output
    rs1_data_out <= rs1_data;
    rs2_data_out <= rs2_data;
    imm_out <= imm;
    rs1_addr_out <= rs1;
    rs2_addr_out <= rs2;
    rd_addr_out <= rd;
    funct3_out <= funct3;
    funct7_out <= funct7;
    opcode_out <= opcode;
    npc_out <= npc_in;
    pc_out <= pc_in;

END Behavioral;