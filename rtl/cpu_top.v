`default_nettype none
module cpu_top#( //use other modules to send specific instructions to provide the output
    parameter test_file = "test_compute.hex",
    parameter addr_bits = 12, // allows for adjustable memory
    parameter hex_dir   = "../selftest/"      // sim only: folder test_file is read from (Icarus runs from rtl/)
)(
    input wire clk,
    input wire reset,
    input wire [3:0] switches,
    output reg [3:0] led_reg,
    output reg halted
);


//Pipelining(Variables)

    //Instruction Fetch / Decode
    reg [31:0] if_id_instr; 
    reg [31:0] if_id_pc;    

    //Instruction Decode / Execute 
    reg [31:0] id_ex_pc;
    reg [31:0] id_ex_imm_i;
    reg [31:0] id_ex_imm_j;
    reg [31:0] id_ex_imm_b;
    reg [31:0] id_ex_imm_s; 
    reg [31:0] id_ex_imm_u;
    reg [31:0] id_ex_data1;
    reg [31:0] id_ex_data2; 
    reg [6:0] id_ex_opcode;        //saved for memory
    reg [6:0] id_ex_funct7;
    reg [2:0] id_ex_funct3; 
    reg id_ex_is_rtype;
    reg id_ex_alu_store;
    reg id_ex_alu_AUIPC;
    reg id_ex_use_funct7;
    reg [2:0] id_ex_alu_op_lo;
    reg [4:0] id_ex_rd;            //saved for write back
    reg id_ex_reg_write;           //saved for write back
    reg [4:0] id_ex_rs1;           //saved for forwarding
    reg [4:0] id_ex_rs2;           //saved for forwarding

    reg [31:0] dmem_rdata; 

    // Execute / Memory
    reg[6:0] ex_mem_opcode;
    reg ex_mem_reg_write;
    reg[31:0] ex_mem_result;
    reg[4:0] ex_mem_rd;
    reg[31:0] ex_mem_imm_u;
    reg [31:0] ex_mem_pc_plus4;

    // Memory / Write Back
    reg[31:0] mem_wb_wb_data;
    reg mem_wb_reg_write;
    reg[4:0] mem_wb_rd;


    wire[31:0] wb_data;
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

//Instruction Fetch Stage

    // Program Counter
    reg [31:0] pc = 32'b0; // holds "address" of current instruction in imem

    // Instruction memory: word-addressed, 32-bit wide
    reg [31:0] imem [0: 2**(addr_bits - 2) - 1]; // instances of imem(an array) that holds 32 bits

    // data memory
    reg [31:0] dmem[0: 2**(addr_bits - 2) - 1];
    
    `ifdef ASIC //asic implementation ROM
        reg  [31:0] instr;   // driven by the always @(*) ROM
        always_comb begin //SV format but only for ASIC to read the ROM on first run 
                          // with always@(*) it won't read first variable which caused iverilog issues
            case(pc[addr_bits - 1: 2]) 
                0: instr = 32'h800000b7;
                1: instr = 32'h0040a103;
                2: instr = 32'h00f17113;
                3: instr = 32'hff810193;
                4: instr = 32'h41d1d213;
                5: instr = 32'h01d1d293;
                6: instr = 32'h00522333;
                7: instr = 32'h00530333;
                8: instr = 32'h0001c663;
                9: instr = 32'h00330333;
                10: instr = 32'h00c0006f;
                11: instr = 32'h40330333;
                12: instr = 32'hfff30313;
                13: instr = 32'h0060a023;
                14: instr = 32'hfcdff06f;
                default: instr = 32'h00000013;   // nop (addi x0, x0, 0): slot 15 is unused padding
            endcase
        end
    `else 
        //before simulation (IF- Instruction Fetch) 
        // Load the same program image into BOTH memories.
        // imem: the CPU fetches instructions from here.
        // dmem: the image also holds data (constants, tables) that no store
        //       instruction ever writes. Loads read dmem, so without this
        //       those loads would return X in simulation.

        wire [31:0] instr;   // driven by the assign
        initial begin // doesn't work on ASIC implementation due to intial block
        `ifdef SYNTHESIS //loads hex file alone since in same folder on Vivado
                $readmemh(test_file, imem); // fills array from the start from hex file
                $readmemh(test_file, dmem); // same as sim, so board and sim start with identical dmem

        `else  // loads specific file path to get to the right hex file 
                $readmemh({hex_dir, test_file}, imem);  // Icarus runs from rtl/
                $readmemh({hex_dir, test_file}, dmem);  // image's .rodata/.data are placed by the linker, never stored; lw reads dmem
        `endif
        end    
        assign instr = imem[pc[addr_bits - 1:2]]; //memory of instructions that is held at the address in pc      
    `endif




///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// Instruction Decode Stage

    // Decode stub — pull out fields, don't act on them yet
    // set bit locations by architecture (R-Type)
    wire [6:0] opcode = if_id_instr[6:0];
    wire [4:0] rd     = if_id_instr[11:7];  // register number
    wire [2:0] funct3 = if_id_instr[14:12];
    wire [4:0] rs1    = if_id_instr[19:15]; // register number
    wire [4:0] rs2    = if_id_instr[24:20]; // register number
    wire [6:0] funct7 = if_id_instr[31:25];

    //Immediate values
    //set bit locations by architecture
    wire [31:0] imm_i = {{20{if_id_instr[31]}}, if_id_instr[31:20]};  // I-type, sign-extended
    wire [31:0] imm_b = {{19{if_id_instr[31]}}, if_id_instr[31], if_id_instr[7], if_id_instr[30:25], if_id_instr[11:8], 1'b0}; // B-Type
    wire [31:0] imm_s = {{21{if_id_instr[31]}}, if_id_instr[30:25], if_id_instr[11:8], if_id_instr[7]};  // S-Type
    wire [31:0] imm_u = {if_id_instr[31], if_id_instr[30:20], if_id_instr[19:12], {12{1'b0}}};  // U-type
    wire [31:0] imm_j = {{12{if_id_instr[31]}}, if_id_instr[19:12], if_id_instr[20], if_id_instr[30:25], if_id_instr[24:21], 1'b0}; // J-type 

////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//Execute Stage    
    
 //ALU operations 
    //ALU data values
    wire[31:0] result;
    wire[31:0] data1, data2;

    //decides which operations to do if R-type / if alu needs to add or sub, etc.
    wire is_rtype = (opcode == 7'b0110011); 

    //decides if i need to store
    wire alu_store = (opcode == 7'b0100011);

    //if AUIPC called then must use different a variable
    wire alu_AUIPC = (opcode == 7'b0010111);

    wire use_funct7 = is_rtype || (opcode == 7'b0010011 && funct3 == 3'b101); //includes the immediate versions of SRL/SRA

    //normal operations vs load operations
    wire [2:0] alu_op_lo = (opcode == 7'b0000011 || opcode == 7'b0100011 || alu_AUIPC)? 3'b000 : funct3; //forces to add if its load/store

    //Forwarding
        //checks if the addresses are equal, there is no x0 being sent, & checks if it writes(if not it fails)
    wire ex_mem_matches_rs1 = ((id_ex_rs1 == ex_mem_rd) && (ex_mem_rd != 0) && ex_mem_reg_write);
    wire mem_wb_matches_rs1 = ((id_ex_rs1 == mem_wb_rd) && (mem_wb_rd != 0) && mem_wb_reg_write);

        //checks if it's fits critera before saving it as the data1 value
    wire [31:0] fwd_a_ex_mem = (ex_mem_matches_rs1)? wb_data:
                               (mem_wb_matches_rs1)? mem_wb_wb_data : id_ex_data1; 

        //checks if the addresses are equal, there is no x0 being sent, & checks if it writes(if not it fails)
    wire ex_mem_matches_rs2 = ((id_ex_rs2 == ex_mem_rd) && (ex_mem_rd != 0) && ex_mem_reg_write);
    wire mem_wb_matches_rs2 = ((id_ex_rs2 == mem_wb_rd) && (mem_wb_rd != 0) && mem_wb_reg_write);

        //checks if it's fits critera before saving it as the data2 value
    wire [31:0] fwd_b_ex_mem = (ex_mem_matches_rs2)? wb_data:
                               (mem_wb_matches_rs2)? mem_wb_wb_data : id_ex_data2; 


    //Branch Operations Mux
    reg comparsion;
    //funct3 dependent outputs
    localparam BEQ = 3'b000;
    localparam BNE = 3'b001;
    localparam BLT = 3'b100; 
    localparam BGE = 3'b101;
    localparam BLTU = 3'b110;
    localparam BGEU = 3'b111;
    //comparsion output dependent on funct3
    always@(*)begin
        case(id_ex_funct3)
            BEQ: comparsion = (fwd_a_ex_mem == fwd_b_ex_mem)? 1:0;
            BNE: comparsion = (fwd_a_ex_mem != fwd_b_ex_mem)? 1:0;
            BLT: comparsion = ($signed(fwd_a_ex_mem) < $signed(fwd_b_ex_mem))? 1:0;
            BGE: comparsion = ($signed(fwd_a_ex_mem) >= $signed(fwd_b_ex_mem))? 1:0;
            BLTU: comparsion = (fwd_a_ex_mem < fwd_b_ex_mem)? 1:0;
            BGEU: comparsion = (fwd_a_ex_mem >= fwd_b_ex_mem)? 1:0;
            default: comparsion = 1'b0;
        endcase
    end
    //decides if you should allowed to branch between to addresses
    wire branch_taken = (id_ex_opcode == 7'b1100011) && comparsion;
    
    //flushing(instructions after a JAL/JALR/Branch the next instruction should be skipped)
    wire flush = (id_ex_opcode == 7'b1101111) || branch_taken || (id_ex_opcode == 7'b1100111);
    

    // PC update 
    always @(posedge clk) begin
        if (reset)
            pc <= 32'b0;
        else if(halted)
            pc <= pc;
        else if(id_ex_opcode == 7'b1101111) //Jump for the JAL function
            pc <= id_ex_pc + id_ex_imm_j;
        else if(branch_taken) //branch function
            pc <= id_ex_pc + id_ex_imm_b;
        else if(id_ex_opcode == 7'b1100111) //Jump for JALR function
            pc <= (fwd_a_ex_mem + id_ex_imm_i) & ({32'hFFFFFFFE});
        else
            pc <=  pc + 4;
    end
   

    alu m2(
        .a((id_ex_alu_AUIPC)? id_ex_pc : fwd_a_ex_mem),
        .b((id_ex_is_rtype)? fwd_b_ex_mem : //dealing with R-type 
           (id_ex_alu_store)? id_ex_imm_s : //if dealing with store force add
           (id_ex_alu_AUIPC)? id_ex_imm_u : id_ex_imm_i), //default: I-type immediate (used by ADDI, JALR, loads)
        .alu_op({id_ex_funct7[5] && id_ex_use_funct7, id_ex_alu_op_lo}),
        .result(result)
    );

    // Originally in memory, but was moved to allow the BRAM in the FPGA to recieve the 
    // address and value early enough
    always@(posedge clk)begin
        if(reset)begin
            led_reg <= 4'd0;
            dmem_rdata <= 32'd0;
        end
        else begin
            //Store
            if(id_ex_opcode == 7'b0100011)begin
                if(result[31])begin
                    if(!result[2])
                        led_reg[3:0] <= fwd_b_ex_mem[3:0];  // since I am working with sw with 0 gap in between instructions 
                end                                         // I must forward the right led pattern 
                else begin // store copy for rs2 to memory 
                    if(id_ex_funct3[2:0] == 3'b010 )         // SW
                        dmem[result[addr_bits - 1:2]] <= fwd_b_ex_mem;     
                    else if(id_ex_funct3[2:0] == 3'b001)     // SH
                        dmem[result[addr_bits - 1:2]][result[1] * 16 +: 16] <= fwd_b_ex_mem[15:0];
                    else if(id_ex_funct3[2:0] == 3'b000)     // SB
                        dmem[result[addr_bits - 1:2]][result[1:0] * 8 +: 8] <= fwd_b_ex_mem[7:0];      
                end
            end

            //Load
            if(id_ex_opcode == 7'b0000011)begin
                if(result[31])begin
                    if(result[2])
                        dmem_rdata <= {{28{1'b0}}, switches[3:0]};
                end
                else begin // data memory Load 
                    if(id_ex_funct3[2:0] == 3'b010)             // LW
                        dmem_rdata <= dmem[result[addr_bits - 1:2]];      
                    else if (id_ex_funct3[2:0] == 3'b000)       // LB
                        dmem_rdata <= { {24{$signed(dmem[result[addr_bits - 1:2]][result[1:0] * 8 + 7])}}, dmem[result[addr_bits - 1:2]][result[1:0] * 8 +: 8]}; 

                    else if (id_ex_funct3[2:0] == 3'b001)       // LH
                        dmem_rdata <= { {16{$signed(dmem[result[addr_bits - 1:2]][result[1] * 16 + 15])}}, dmem[result[addr_bits - 1:2]][result[1] * 16 +: 16]}; 

                    else if (id_ex_funct3[2:0] == 3'b100)       // LBU
                        dmem_rdata <= {24'b0, dmem[result[addr_bits - 1:2]][result[1:0] * 8 +: 8]}; 

                    else if (id_ex_funct3[2:0] == 3'b101)       // LHU
                        dmem_rdata <= {16'b0, dmem[result[addr_bits - 1:2]][result[1] * 16 +: 16]}; 
                end
            end
        end
    end
   

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//Memory Stage

    assign wb_data = (ex_mem_opcode == 7'b1101111 || ex_mem_opcode == 7'b1100111)? ex_mem_pc_plus4 : // JAL / JALR 
                     (ex_mem_opcode == 7'b0000011)? dmem_rdata : //bypasses alu since it's unneccessary
                     (ex_mem_opcode == 7'b0110111)? ex_mem_imm_u : ex_mem_result; //LUI bypasses alu also
    
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

// Write Back Stage

    //Write Enable to Registers
    //list of possible operation codes that allow for the function to write into the registers
    wire reg_write = (opcode == 7'b0110111) ||                          // U-type (LUI - upper immediate)
                     (opcode == 7'b0010111) ||                          // U-type (AUIPC - upper immediate)
                     (opcode == 7'b1101111) ||                          // J-type (JAL - jumps)
                     (opcode == 7'b1100111) ||                          // I-type (JALR - jumps)
                     (opcode == 7'b0010011) ||                          // I-type (OPI - Register-Register Arithmetic Immediate)
                     (opcode == 7'b0000011) ||                          // I-type (LOAD - LB, LH, LW, LBU, LHU)
                     (opcode == 7'b0110011);                            // R-type (OP - Register-Register Arithmetic)

    //writes the data / sets the data1 & data2
    regfile m1(
        .clk(clk),
        .rs1_addr(rs1),
        .rs2_addr(rs2),
        .rd_addr(mem_wb_rd),
        .rd_data(mem_wb_wb_data),
        .write_enable(mem_wb_reg_write),
        .rs1_data(data1),
        .rs2_data(data2)
    );


//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

//DEBUGGING   
    wire is_ebreak = (opcode == 7'b1110011) && (if_id_instr[31:20] == 12'd1);
    wire is_ecall = (opcode == 7'b1110011) && (if_id_instr[31:20] == 12'd0);

    always@(posedge clk)begin
        if(reset)begin
            halted <= 0;
        end
        else if(~flush && (is_ebreak || is_ecall) )begin
            halted <= 1;
        end
    end
    `ifdef DEBUG_TRACE //call -DDEBUG_TRACE in the iverilog statement to include the line by line outputs and if not called its removed
                       // Arch test are long so it's better to not print everything into a log
        // Debug: print what's happening each cycle
        always @(posedge clk) begin
        if (!reset && !halted)
            $display("IF: pc=%0d | ID: instr=%h rs1=%0d rs2=%0d rd=%0d | EX: op=%b rs1=%0d rd=%0d res=%0d | MEM: rd=%0d wb=%0d | WB: rd=%0d data=%0d rw=%b",
                pc,
                if_id_instr, rs1, rs2, rd,
                id_ex_opcode, id_ex_rs1, id_ex_rd, result,
                ex_mem_rd, wb_data,
                mem_wb_rd, mem_wb_wb_data, mem_wb_reg_write
                );
        end
    `endif
    
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//Pipelining(saving instructions from previous states to be used)
 
 // IF(Instruction Fetch) / ID (Instruction Decode)

    always@(posedge clk)begin
        if(reset)begin
            if_id_instr <= 32'd0;
            if_id_pc <= 32'd0;
        end
        else if(halted)begin
            if_id_instr <= 32'd0;
        end
        else if(flush) 
            if_id_instr <= 32'd0;
        else begin
            if_id_instr <= instr;
            if_id_pc <= pc;
        end
        
    end    

  // ID (Instruction Decode) / EX (Execute)

    always@(posedge clk)begin
        if(reset)begin
            id_ex_pc <= 32'd0;
            id_ex_imm_i <= 32'd0;
            id_ex_imm_j <= 32'd0;
            id_ex_imm_b <= 32'd0;
            id_ex_imm_s <= 32'd0;
            id_ex_imm_u <= 32'd0;
            id_ex_data1 <= 32'd0;
            id_ex_data2 <= 32'd0;
            id_ex_opcode <= 7'd0;
            id_ex_funct7 <= 7'd0;
            id_ex_funct3 <= 3'd0;
            id_ex_is_rtype <= 0;
            id_ex_alu_store <= 0;
            id_ex_alu_AUIPC <= 0;
            id_ex_use_funct7 <= 0;
            id_ex_alu_op_lo <= 3'd0;
            id_ex_rd <= 5'd0;
            id_ex_reg_write <= 0;
            id_ex_rs1 <= 5'd0;
            id_ex_rs2 <= 5'd0;
        end
        else if(flush)begin 
            id_ex_opcode <= 7'b0000000;
            id_ex_reg_write <= 1'b0; 
        end
        else begin
            id_ex_pc <= if_id_pc;
            id_ex_imm_i <= imm_i;
            id_ex_imm_j <= imm_j;
            id_ex_imm_b <= imm_b;
            id_ex_imm_s <= imm_s;
            id_ex_imm_u <= imm_u;
            id_ex_data1 <= data1;
            id_ex_data2 <= data2;
            id_ex_opcode <= opcode;
            id_ex_funct7 <= funct7;
            id_ex_funct3 <= funct3;
            id_ex_is_rtype <= is_rtype;
            id_ex_alu_store <= alu_store;
            id_ex_alu_AUIPC <= alu_AUIPC;
            id_ex_use_funct7 <= use_funct7;
            id_ex_alu_op_lo <= alu_op_lo;
            id_ex_rd <= rd;
            id_ex_reg_write <= reg_write;
            id_ex_rs1 <= rs1;
            id_ex_rs2 <= rs2;
        end
    end    

   // EX(Execute) / MEM(Memory)
    always@(posedge clk)begin
        if(reset)begin
            //ex_mem_opcode;
            ex_mem_reg_write <= 0;
            ex_mem_result <= 32'd0;
            ex_mem_rd <= 5'd0;
            ex_mem_imm_u <= 32'd0;
            ex_mem_pc_plus4 <= 32'd0;
            ex_mem_opcode <= 7'd0;
        end
        else begin
            ex_mem_reg_write <= id_ex_reg_write;
            ex_mem_result <= result;
            ex_mem_rd <= id_ex_rd;
            ex_mem_imm_u <= id_ex_imm_u;
            ex_mem_opcode <= id_ex_opcode;
            ex_mem_pc_plus4 <= id_ex_pc + 4;
        end
    end

    // Memory / Write back
    always@(posedge clk)begin
        if(reset)begin
            mem_wb_wb_data <= 32'd0;
            mem_wb_reg_write <= 0;
            mem_wb_rd <= 5'd0;
        end
        else begin
            mem_wb_wb_data <= wb_data;
            mem_wb_reg_write <= ex_mem_reg_write;
            mem_wb_rd <= ex_mem_rd;
        end
    end

endmodule

`default_nettype wire