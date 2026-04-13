LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

-- CPU: pipeline registers + wiring between stages
-- Stages: IF -> ID -> EX -> MEM -> WB
ENTITY cpu IS
    PORT (
        clk : IN STD_LOGIC;
        rst : IN STD_LOGIC;

        -- Instruction memory load interface (testbench)
        imem_writedata : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        imem_address   : IN INTEGER RANGE 0 TO 1023; -- 1024 total instructions
        imem_memwrite  : IN STD_LOGIC;

        -- Data memory dump interface (testbench)
        dmem_dump_addr : IN  INTEGER RANGE 0 TO 8191; -- 32768 bytes / 4 bytes/inst = 8192 lines
        dmem_dump_data : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- Register file dump interface (testbench)
        reg_dump_addr : IN  STD_LOGIC_VECTOR(4 DOWNTO 0);
        reg_dump_data : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- Debug outputs
        pc_out    : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        instr_out : OUT STD_LOGIC_VECTOR(31 DOWNTO 0)
    );
END cpu;

ARCHITECTURE Behavioral OF cpu IS

    CONSTANT NOP : STD_LOGIC_VECTOR(31 DOWNTO 0) := x"00000013"; -- addi x0, x0, 0

    -- ==========================
    -- Hazard / branch control
    -- ==========================
    SIGNAL stall : STD_LOGIC := '0';
    SIGNAL flush : STD_LOGIC := '0';

    -- ==========================
    -- IF stage outputs
    -- ==========================
    SIGNAL if_pc    : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL if_npc   : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL if_instr : STD_LOGIC_VECTOR(31 DOWNTO 0);

    -- ==========================
    -- IF/ID pipeline register
    -- ==========================
    SIGNAL ifid_pc    : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL ifid_npc   : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL ifid_instr : STD_LOGIC_VECTOR(31 DOWNTO 0) := NOP;

    -- ==========================
    -- ID stage outputs
    -- ==========================
    SIGNAL id_rs1_data : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL id_rs2_data : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL id_imm      : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL id_rs1_addr : STD_LOGIC_VECTOR(4 DOWNTO 0);
    SIGNAL id_rs2_addr : STD_LOGIC_VECTOR(4 DOWNTO 0);
    SIGNAL id_rd_addr  : STD_LOGIC_VECTOR(4 DOWNTO 0);
    SIGNAL id_funct3   : STD_LOGIC_VECTOR(2 DOWNTO 0);
    SIGNAL id_funct7   : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL id_opcode   : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL id_npc      : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL id_pc       : STD_LOGIC_VECTOR(31 DOWNTO 0);

    -- ==========================
    -- ID/EX pipeline register
    -- ==========================
    SIGNAL idex_rs1_data : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL idex_rs2_data : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL idex_imm      : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL idex_rs1_addr : STD_LOGIC_VECTOR(4 DOWNTO 0)  := (OTHERS => '0');
    SIGNAL idex_rs2_addr : STD_LOGIC_VECTOR(4 DOWNTO 0)  := (OTHERS => '0');
    SIGNAL idex_rd_addr  : STD_LOGIC_VECTOR(4 DOWNTO 0)  := (OTHERS => '0');
    SIGNAL idex_funct3   : STD_LOGIC_VECTOR(2 DOWNTO 0)  := (OTHERS => '0');
    SIGNAL idex_funct7   : STD_LOGIC_VECTOR(6 DOWNTO 0)  := (OTHERS => '0');
    SIGNAL idex_opcode   : STD_LOGIC_VECTOR(6 DOWNTO 0)  := "0010011";
    SIGNAL idex_pc       : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL idex_npc      : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');

    -- ==========================
    -- EX stage outputs
    -- ==========================
    SIGNAL ex_alu_result   : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL ex_rs2_data     : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL ex_rd_addr      : STD_LOGIC_VECTOR(4 DOWNTO 0);
    SIGNAL ex_opcode       : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL ex_branch_taken : STD_LOGIC;
    SIGNAL ex_branch_target : STD_LOGIC_VECTOR(31 DOWNTO 0);

    -- ==========================
    -- EX/MEM pipeline register
    -- ==========================
    SIGNAL exmem_alu_result    : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL exmem_rs2_data      : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL exmem_rd_addr       : STD_LOGIC_VECTOR(4 DOWNTO 0)  := (OTHERS => '0');
    SIGNAL exmem_opcode        : STD_LOGIC_VECTOR(6 DOWNTO 0)  := "0010011";
    SIGNAL exmem_branch_taken  : STD_LOGIC := '0';
    SIGNAL exmem_branch_target : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');

    -- ==========================
    -- MEM stage outputs
    -- ==========================
    SIGNAL mem_alu_result : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL mem_load_data  : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL mem_rd_addr    : STD_LOGIC_VECTOR(4 DOWNTO 0);
    SIGNAL mem_opcode     : STD_LOGIC_VECTOR(6 DOWNTO 0);

    -- ==========================
    -- MEM/WB pipeline register
    -- ==========================
    SIGNAL memwb_alu_result : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL memwb_load_data  : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL memwb_rd_addr    : STD_LOGIC_VECTOR(4 DOWNTO 0)  := (OTHERS => '0');
    SIGNAL memwb_opcode     : STD_LOGIC_VECTOR(6 DOWNTO 0)  := "0010011";

    -- ==========================
    -- WB stage signals
    -- ==========================
    SIGNAL wb_rd_addr  : STD_LOGIC_VECTOR(4 DOWNTO 0);
    SIGNAL wb_rd_data  : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL wb_rd_write : STD_LOGIC;

    -- ==========================
    -- Hazard detection helper signals
    -- ==========================
    SIGNAL id_uses_rs1 : STD_LOGIC;
    SIGNAL id_uses_rs2 : STD_LOGIC;

BEGIN
    -- IF Stage
    IF_STAGE : ENTITY work.if_stage
        PORT MAP(
            clk            => clk,
            rst            => rst,
            stall          => stall,
            branch_taken   => exmem_branch_taken,   -- branch_taken driven from EX/MEM register, per spec
            branch_target  => exmem_branch_target,  -- from EX/MEM register per spec
            imem_writedata => imem_writedata,
            imem_address   => imem_address,
            imem_memwrite  => imem_memwrite,
            pc_out         => if_pc,
            npc_out        => if_npc,
            instr_out      => if_instr
        );

    -- IF/ID Pipeline Register
    PROCESS (clk, rst)
    BEGIN
        IF rst = '1' THEN
            ifid_pc    <= (OTHERS => '0');
            ifid_npc   <= (OTHERS => '0');
            ifid_instr <= NOP;
        ELSIF rising_edge(clk) THEN
            IF flush = '1' THEN
                ifid_pc    <= (OTHERS => '0');
                ifid_npc   <= (OTHERS => '0');
                ifid_instr <= NOP;
            ELSIF stall = '0' THEN
                ifid_pc    <= if_pc;
                ifid_npc   <= if_npc;
                ifid_instr <= if_instr;
            END IF;
        END IF;
    END PROCESS;

    -- ID Stage
    ID_STAGE : ENTITY work.id_stage
        PORT MAP(
            clk          => clk,
            rst          => rst,
            instr_in     => ifid_instr,
            npc_in       => ifid_npc,
            pc_in        => ifid_pc,
            rd_addr      => wb_rd_addr,
            rd_data      => wb_rd_data,
            rd_write     => wb_rd_write,
            rs1_data_out => id_rs1_data,
            rs2_data_out => id_rs2_data,
            imm_out      => id_imm,
            rs1_addr_out => id_rs1_addr,
            rs2_addr_out => id_rs2_addr,
            rd_addr_out  => id_rd_addr,
            funct3_out   => id_funct3,
            funct7_out   => id_funct7,
            opcode_out   => id_opcode,
            npc_out      => id_npc,
            pc_out       => id_pc,
            reg_dump_addr => reg_dump_addr,
            reg_dump_data => reg_dump_data
        );

    -- we check if current instruction uses rs1, rs2 (rs1 not used for U-type, J-type instr. rs2 not used for I-type, U-type, J-type instr)
    id_uses_rs1 <= '1' WHEN id_opcode = "0110011"   -- R-type
                        OR  id_opcode = "0010011"    -- I-type ALU
                        OR  id_opcode = "0000011"    -- lw
                        OR  id_opcode = "0100011"    -- sw
                        OR  id_opcode = "1100011"    -- branches
                        OR  id_opcode = "1100111"    -- jalr
                   ELSE '0';

    id_uses_rs2 <= '1' WHEN id_opcode = "0110011"   -- R-type
                        OR  id_opcode = "0100011"    -- sw
                        OR  id_opcode = "1100011"    -- branches
                   ELSE '0';

    -- HAZARD DETECTION
    PROCESS (id_uses_rs1, id_uses_rs2, id_rs1_addr, id_rs2_addr,
             idex_rd_addr, idex_opcode, exmem_rd_addr, exmem_opcode)
    BEGIN
        stall <= '0';

        -- Check against EX stage (1 cycle ahead)
        -- 1. check if instruction ahead writes to non-zero register.
        -- 2. checking if the instruction ahead writes to any register (everythign except sw and branching)
        -- 3. we will use condition (id_rs1_used && idex_rd == id_rs1) || (id_rs2_used && idex_rd == id_rs2) to see if next instruction's output matches one of our inputs
        -- if this condtion is met, hazard occurs.
        IF idex_rd_addr /= "00000" THEN
            IF idex_opcode = "0110011" OR idex_opcode = "0010011"
               OR idex_opcode = "0000011" OR idex_opcode = "1101111"
               OR idex_opcode = "1100111" OR idex_opcode = "0110111"
               OR idex_opcode = "0010111" THEN
                IF (id_uses_rs1 = '1' AND id_rs1_addr = idex_rd_addr)
                   OR (id_uses_rs2 = '1' AND id_rs2_addr = idex_rd_addr) THEN
                    stall <= '1';
                END IF;
            END IF;
        END IF;

        -- Same hazard check logic in the memory stage.
        IF exmem_rd_addr /= "00000" THEN
            IF exmem_opcode = "0110011" OR exmem_opcode = "0010011"
               OR exmem_opcode = "0000011" OR exmem_opcode = "1101111"
               OR exmem_opcode = "1100111" OR exmem_opcode = "0110111"
               OR exmem_opcode = "0010111" THEN
                IF (id_uses_rs1 = '1' AND id_rs1_addr = exmem_rd_addr)
                   OR (id_uses_rs2 = '1' AND id_rs2_addr = exmem_rd_addr) THEN
                    stall <= '1';
                END IF;
            END IF;
        END IF;
    END PROCESS;

    -- flush when branch reaches MEM stage
    flush <= exmem_branch_taken;

    -- ======================================
    -- ID/EX Pipeline Register
    -- On flush or stall: insert bubble (NOP)
    -- ======================================
    PROCESS (clk, rst)
    BEGIN
        IF rst = '1' THEN
            idex_rs1_data <= (OTHERS => '0');
            idex_rs2_data <= (OTHERS => '0');
            idex_imm      <= (OTHERS => '0');
            idex_rs1_addr <= (OTHERS => '0');
            idex_rs2_addr <= (OTHERS => '0');
            idex_rd_addr  <= (OTHERS => '0');
            idex_funct3   <= (OTHERS => '0');
            idex_funct7   <= (OTHERS => '0');
            idex_opcode   <= "0010011";
            idex_pc       <= (OTHERS => '0');
            idex_npc      <= (OTHERS => '0');
        ELSIF rising_edge(clk) THEN
            IF flush = '1' OR stall = '1' THEN -- insertr addi $x0, $x0, 0
                idex_rs1_data <= (OTHERS => '0');
                idex_rs2_data <= (OTHERS => '0');
                idex_imm      <= (OTHERS => '0');
                idex_rs1_addr <= (OTHERS => '0');
                idex_rs2_addr <= (OTHERS => '0');
                idex_rd_addr  <= (OTHERS => '0');
                idex_funct3   <= (OTHERS => '0');
                idex_funct7   <= (OTHERS => '0');
                idex_opcode   <= "0010011";
                idex_pc       <= (OTHERS => '0');
                idex_npc      <= (OTHERS => '0');
            ELSE
                idex_rs1_data <= id_rs1_data;
                idex_rs2_data <= id_rs2_data;
                idex_imm      <= id_imm;
                idex_rs1_addr <= id_rs1_addr;
                idex_rs2_addr <= id_rs2_addr;
                idex_rd_addr  <= id_rd_addr;
                idex_funct3   <= id_funct3;
                idex_funct7   <= id_funct7;
                idex_opcode   <= id_opcode;
                idex_pc       <= id_pc;
                idex_npc      <= id_npc;
            END IF;
        END IF;
    END PROCESS;

    -- ================================================================
    -- EX Stage
    -- ================================================================
    EX_STAGE : ENTITY work.ex_stage
        PORT MAP(
            rs1_data      => idex_rs1_data,
            rs2_data      => idex_rs2_data,
            imm           => idex_imm,
            pc            => idex_pc,
            npc           => idex_npc,
            rs1_addr      => idex_rs1_addr,
            rs2_addr      => idex_rs2_addr,
            rd_addr       => idex_rd_addr,
            funct3        => idex_funct3,
            funct7        => idex_funct7,
            opcode        => idex_opcode,
            alu_result    => ex_alu_result,
            rs2_data_out  => ex_rs2_data,
            rd_addr_out   => ex_rd_addr,
            opcode_out    => ex_opcode,
            funct3_out    => open,          -- not needed past EX
            branch_taken  => ex_branch_taken,
            branch_target => ex_branch_target
        );

    -- ========================
    -- EX/MEM Pipeline Register
    -- insert NOP on flush
    -- ========================
    PROCESS (clk, rst)
    BEGIN
        IF rst = '1' THEN
            exmem_alu_result    <= (OTHERS => '0');
            exmem_rs2_data      <= (OTHERS => '0');
            exmem_rd_addr       <= (OTHERS => '0');
            exmem_opcode        <= "0010011";
            exmem_branch_taken  <= '0';
            exmem_branch_target <= (OTHERS => '0');
        ELSIF rising_edge(clk) THEN
            IF flush = '1' THEN
                exmem_alu_result    <= (OTHERS => '0');
                exmem_rs2_data      <= (OTHERS => '0');
                exmem_rd_addr       <= (OTHERS => '0');
                exmem_opcode        <= "0010011"; 
                exmem_branch_taken  <= '0';
                exmem_branch_target <= (OTHERS => '0');
            ELSE
                exmem_alu_result    <= ex_alu_result;
                exmem_rs2_data      <= ex_rs2_data;
                exmem_rd_addr       <= ex_rd_addr;
                exmem_opcode        <= ex_opcode;
                exmem_branch_taken  <= ex_branch_taken;
                exmem_branch_target <= ex_branch_target;
            END IF;
        END IF;
    END PROCESS;

    -- ================================================================
    -- MEM Stage
    -- ================================================================
    MEM_STAGE : ENTITY work.mem_stage
        PORT MAP(
            clk            => clk,
            rst            => rst,
            alu_result     => exmem_alu_result,
            rs2_data       => exmem_rs2_data,
            rd_addr        => exmem_rd_addr,
            opcode         => exmem_opcode,
            dmem_dump_addr => dmem_dump_addr,
            dmem_dump_data => dmem_dump_data,
            alu_result_out => mem_alu_result,
            load_data_out  => mem_load_data,
            rd_addr_out    => mem_rd_addr,
            opcode_out     => mem_opcode
        );

    -- ================================================================
    -- MEM/WB Pipeline Register
    -- Note: WB->ID same-cycle hazard handled by write-before-read in register_file. no stall needed here.
    -- ================================================================
    PROCESS (clk, rst)
    BEGIN
        IF rst = '1' THEN
            memwb_alu_result <= (OTHERS => '0');
            memwb_load_data  <= (OTHERS => '0');
            memwb_rd_addr    <= (OTHERS => '0');
            memwb_opcode     <= "0010011";
        ELSIF rising_edge(clk) THEN
            memwb_alu_result <= mem_alu_result;
            memwb_load_data  <= mem_load_data;
            memwb_rd_addr    <= mem_rd_addr;
            memwb_opcode     <= mem_opcode;
        END IF;
    END PROCESS;

    -- WB stage
    wb_rd_data <= memwb_load_data WHEN memwb_opcode = "0000011"  -- lw
                  ELSE memwb_alu_result; -- per spec, wb is either load or alu instruction

    wb_rd_addr <= memwb_rd_addr;
    -- writeback for all instructions except branching and sw.
    wb_rd_write <= '1' WHEN (memwb_opcode = "0110011"   -- R-type
                          OR memwb_opcode = "0010011"   -- I-type ALU
                          OR memwb_opcode = "0000011"   -- lw
                          OR memwb_opcode = "1101111"   -- jal
                          OR memwb_opcode = "1100111"   -- jalr
                          OR memwb_opcode = "0110111"   -- lui
                          OR memwb_opcode = "0010111")  -- auipc
                         AND memwb_rd_addr /= "00000"
                  ELSE '0';

    -- Debug outputs
    pc_out    <= if_pc;
    instr_out <= if_instr;

END Behavioral;