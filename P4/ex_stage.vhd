LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

-- EX Stage
--   1. Select ALU inputs (rs1/PC for A, rs2/imm for B)
--   2. Perform ALU operation
--   3. Evaluate branch condition, and compute branch_taken flag and branch_target

ENTITY ex_stage IS
    PORT (
        -- From ID/EX pipeline register
        rs1_data : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        rs2_data : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        imm : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        pc : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        npc : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        rs1_addr : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        rs2_addr : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        rd_addr : IN STD_LOGIC_VECTOR(4 DOWNTO 0);
        funct3 : IN STD_LOGIC_VECTOR(2 DOWNTO 0);
        funct7 : IN STD_LOGIC_VECTOR(6 DOWNTO 0);
        opcode : IN STD_LOGIC_VECTOR(6 DOWNTO 0);

        -- Outputs to EX/MEM pipeline register
        alu_result : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        rs2_data_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0); -- for stores
        rd_addr_out : OUT STD_LOGIC_VECTOR(4 DOWNTO 0);
        opcode_out : OUT STD_LOGIC_VECTOR(6 DOWNTO 0);
        funct3_out : OUT STD_LOGIC_VECTOR(2 DOWNTO 0);
        npc_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        -- Branch control (goes back to IF stage)
        branch_taken : OUT STD_LOGIC;
        branch_target : OUT STD_LOGIC_VECTOR(31 DOWNTO 0)
    );
END ex_stage;

ARCHITECTURE Behavioral OF ex_stage IS

    SIGNAL alu_a : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL alu_b : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL alu_out : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL target : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL taken : STD_LOGIC;

BEGIN
    -- set alu inputs accordingly
    alu_a <= rs1_data;
    -- alu b = rs2 only for R-type, rest use imm as alu input
    alu_b <= rs2_data WHEN opcode = "0110011" ELSE
        imm;

    -- selecting operation (from the 23 instructions)
    PROCESS (opcode, funct3, funct7, alu_a, alu_b, npc, imm, pc, rs1_data)
    BEGIN
        alu_out <= (OTHERS => '0');
        target <= STD_LOGIC_VECTOR(unsigned(pc) + unsigned(imm)); --set default target to pc + imm, only jalr is different
        taken <= '0'; -- branch not taken by default
        CASE opcode IS
                -- R-type
            WHEN "0110011" =>
                CASE funct3 IS
                    WHEN "000" =>
                        IF funct7 = "0000000" THEN -- add
                            alu_out <= STD_LOGIC_VECTOR(signed(alu_a) + signed(alu_b));
                        ELSIF funct7 = "0000001" THEN --mul
                            alu_out <= STD_LOGIC_VECTOR(resize(signed(alu_a) * signed(alu_b), 32)); -- lower 32 bits of rs1 * rs2
                        ELSIF funct7 = "0100000" THEN -- sub
                            alu_out <= STD_LOGIC_VECTOR(signed(alu_a) - signed(alu_b));
                        ELSE
                            alu_out <= (OTHERS => '0');
                        END IF;
                    WHEN "001" => -- sll
                        alu_out <= STD_LOGIC_VECTOR(shift_left(unsigned(alu_a), to_integer(unsigned(alu_b(4 DOWNTO 0)))));
                    WHEN "101" =>
                        IF funct7 = "0100000" THEN -- sra, MSB extends
                            alu_out <= STD_LOGIC_VECTOR(shift_right(signed(alu_a), to_integer(unsigned(alu_b(4 DOWNTO 0)))));
                        ELSE -- srl
                            alu_out <= STD_LOGIC_VECTOR(shift_right(unsigned(alu_a), to_integer(unsigned(alu_b(4 DOWNTO 0)))));
                        END IF;
                    WHEN "110" => -- or
                        alu_out <= alu_a OR alu_b;
                    WHEN "111" => -- and
                        alu_out <= alu_a AND alu_b;
                    WHEN OTHERS =>
                        alu_out <= (OTHERS => '0');
                END CASE;

                -- I-type (alu_b = imm)
            WHEN "0010011" =>
                CASE funct3 IS
                    WHEN "000" => -- addi
                        alu_out <= STD_LOGIC_VECTOR(signed(alu_a) + signed(alu_b));
                    WHEN "010" => -- slti 
                        IF signed(alu_a) < signed(alu_b) THEN
                            alu_out <= (0 => '1', OTHERS => '0');
                        ELSE
                            alu_out <= (OTHERS => '0');
                        END IF;
                    WHEN "100" => -- xori
                        alu_out <= alu_a XOR alu_b;
                    WHEN "110" => -- ori
                        alu_out <= alu_a OR alu_b;
                    WHEN "111" => -- andi
                        alu_out <= alu_a AND alu_b;
                    WHEN OTHERS =>
                        alu_out <= (OTHERS => '0');
                END CASE;
            WHEN "0000011" | "0100011" => -- lw/sw (rs1 + imm)
                alu_out <= STD_LOGIC_VECTOR(signed(alu_a) + signed(alu_b));
            WHEN "1100011" => -- Branches, if taken, set branch_taken flag, and update branch_target
                CASE funct3 IS
                    WHEN "000" => -- beq
                        IF rs1_data = rs2_data THEN
                            taken <= '1';
                        END IF;
                    WHEN "001" => -- bne
                        IF rs1_data /= rs2_data THEN
                            taken <= '1';
                        END IF;
                    WHEN "100" => -- blt
                        IF signed(rs1_data) < signed(rs2_data) THEN
                            taken <= '1';
                        END IF;
                    WHEN "101" => -- bge
                        IF signed(rs1_data) >= signed(rs2_data) THEN
                            taken <= '1';
                        END IF;
                    WHEN OTHERS =>
                        taken <= '0';
                END CASE;
            WHEN "1101111" => -- JAL: result = PC+4 (return address), target = PC + imm
                alu_out <= npc;
                taken <= '1';
            WHEN "1100111" => -- jalr, pc = rs1 + imm * not pc += imm
                alu_out <= npc;
                taken <= '1';
                target <= STD_LOGIC_VECTOR(unsigned(rs1_data) + unsigned(imm));
            WHEN "0110111" => -- lui, shifting already done in id stage
                alu_out <= imm;
            WHEN "0010111" => -- auipc
                alu_out <= STD_LOGIC_VECTOR(unsigned(pc) + unsigned(imm));
            WHEN OTHERS =>
                alu_out <= (OTHERS => '0');
        END CASE;
    END PROCESS;

    -- sync
    alu_result <= alu_out;
    rs2_data_out <= rs2_data;
    rd_addr_out <= rd_addr;
    opcode_out <= opcode;
    funct3_out <= funct3;
    npc_out <= npc;
    branch_target <= target;
    branch_taken <= taken;

END Behavioral;