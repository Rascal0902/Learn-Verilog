`timescale 1ns/1ns


module RV32I (
            input         clk, reset_n,    // clock and reset signals
          output [31:0] pc,                  // program counter for instruction fetch
          input  [31:0] instF,              // incoming instruction
          output        MemWren,           // 'memory write' control signal
          output [31:0] Memaddr,          // memory address 
          output [31:0] MemWdata,         // data to write to memory
          input  [31:0] MemRdata,
          output [1:0] fw1E,
          output [1:0] fw2E,
          output [1:0] fw3E,
          output [4:0] rs1E,
          output [4:0] rs2E,
          output [4:0] rdM,
          output [4:0] rdW
          );         // data read from memory

  // Controller <-> Datapath control signals
  wire        auipc, lui;
  wire        alusrc, regwrite;
  wire [4:0]  alucontrol;
  wire        memtoreg, memwrite;
  wire        branch, jal, jalr;

  // Register to hazard module
   wire [4:0] rs1D, rs2D, rdE;

  reg  [31:0] instD;

  /********** TODO **********/
  // wires for hazard unit
  // wire [1:0]  fw1E;
  // wire [1:0]  fw2E;
  // wire [1:0]  fw3E;

  // ff for instruction Fetch -> Decode
  // IF/ID Pipeline Register (instD) 
  // Behavior -> reset : clear instruction to 0 
  // on branch/jump flush (pcsrcE = 1) -> insert a bubble
  // on stall = 1 -> hold the current instruction 
  // otherwise -> instD = instF (new instruction)
  always@(negedge clk, negedge reset_n)
  begin
    if (!reset_n)
      instD <= 'd0; // reset
      /********** TODO **********/
    else if (pcsrcE)
      instD <= 'd0; // flush
    else if (!stall)
      instD <= instF; // normal flow
    else
      instD <= instD; // stall
  end

  // Instantiate Controller -> make controll signal
  controller i_controller(
      .opcode      (instD[6:0]), 
      .funct7      (instD[31:25]), 
      .funct3      (instD[14:12]), 
      .auipc      (auipc),
      .lui      (lui),
      .memtoreg   (memtoreg),
      .memwrite   (memwrite),
      .branch      (branch),
      .alusrc      (alusrc),
      .regwrite   (regwrite),
      .jal      (jal),
      .jalr      (jalr),
      .alucontrol   (alucontrol));

  // Instantiate Datapath -> implements the 5 pipeline stages
  datapath i_datapath(
      .clk      (clk),
      .reset_n   (reset_n),
      .auipc      (auipc),
      .lui      (lui),
      .memtoreg   (memtoreg),
      .memwrite   (memwrite),
      .branch      (branch),
      .alusrc      (alusrc),
      .regwrite   (regwrite),
      .jal      (jal),
      .jalr      (jalr),
      .alucontrol   (alucontrol),
      .pc         (pc),
      .instD      (instD),
    .MemWren (MemWren),
      .Memaddr      (Memaddr), 
      .MemWdata   (MemWdata),
      .MemRdata   (MemRdata),
    /********** TODO **********/
    // inout for hazard unit
    .stall (stall),

    .rs1D (rs1D),
    .rs2D (rs2D),
    .rdE (rdE),

    .rs1E (rs1E),
    .rs2E (rs2E),
    .rdM (rdM),
    .rdW (rdW),

    .regwriteM (regwriteM),
    .regwriteW (regwriteW),
    .memtoregE (memtoregE),

    .pcsrcE (pcsrcE),

    .fw1E (fw1E),
    .fw2E (fw2E),
    .fw3E (fw3E)
    );

    // Detceting hazards for stall, fowarding
    hazard i_hazard( 
    /********** TODO **********/
    // inout for hazard unit
    .clk (clk),
    .reset_n (reset_n),

    .rs1D (rs1D),
    .rs2D (rs2D),
    .rdE (rdE),

    .rs1E (rs1E),
    .rs2E (rs2E),
    .rdM (rdM),
    .rdW (rdW),

    .regwriteM (regwriteM),
    .regwriteW (regwriteW),
    .memtoregE (memtoregE),

    .fw1E (fw1E),
    .fw2E (fw2E),
    .fw3E (fw3E),

    .stall (stall)
    );

endmodule

//
// Instruction Decoder 
// to generate control signals for datapath
//

`define OP_R       7'b0110011
`define OP_I_Arith    7'b0010011
`define OP_I_Load   7'b0000011 
`define OP_I_JALR   7'b1100111 
`define OP_S        7'b0100011 
`define OP_B        7'b1100011 
`define OP_U_LUI    7'b0110111
`define OP_J_JAL    7'b1101111

module controller(input  [6:0] opcode,
                  input  [6:0] funct7,
                  input  [2:0] funct3,
                  output       auipc,
                  output       lui,
                  output       alusrc,
                  output [4:0] alucontrol,
                  output       branch,
                  output       jal,
                  output       jalr,
                  output       memtoreg,
                  output       memwrite,
                  output       regwrite);

   maindec i_maindec(
      .opcode      (opcode),
      .auipc      (auipc),
      .lui      (lui),
      .memtoreg   (memtoreg),
      .memwrite   (memwrite),
      .branch      (branch),
      .alusrc      (alusrc),
      .regwrite   (regwrite),
      .jal      (jal),
      .jalr      (jalr));

   aludec i_aludec( 
      .opcode     (opcode),
      .funct7     (funct7),
      .funct3     (funct3),
      .alucontrol (alucontrol));

endmodule

//
// Main decoder generates all control signals except alucontrol 
//
module maindec(input  [6:0] opcode,          // opcode
               output       auipc,             // AUIPC
               output       lui,               // LUI
               output       regwrite,       // register write
               output       alusrc,          // ALU source
               output       memtoreg, memwrite, // memory to register, memory write
               output       branch,          // branch
               output       jal,               // JAL
               output       jalr);             // JALR
  reg [8:0] controls;

  assign {auipc, lui, regwrite, alusrc, memtoreg, memwrite, branch, jal, jalr} = controls;

  always @(*)
  begin
    case(opcode)
      `OP_R:            controls <= 9'b0010_0000_0; 
      `OP_I_Arith:    controls <= 9'b0011_0000_0;
      `OP_I_Load:    controls <= 9'b0011_1000_0; 
      `OP_S:            controls <= 9'b0001_x100_0; 
      `OP_B:            controls <= 9'b0000_x010_0; 
      `OP_U_LUI:       controls <= 9'b0111_0000_0; 
      `OP_J_JAL:       controls <= 9'b0011_0001_0; 
      `OP_I_JALR:     controls <= 9'b0011_0000_1; 
      default:       controls <= 9'b0000_0000_0;
    endcase
  end

endmodule

//
// ALU decoder generates ALU control signal (alucontrol)
//
module aludec(input      [6:0] opcode,       // opcode
              input      [6:0] funct7,       // funct7
              input      [2:0] funct3,       // funct3
              output reg [4:0] alucontrol); // ALU control signal

  always @(*)
    case(opcode)
      `OP_R:       // R-type
      begin
        case({funct7,funct3})
      10'b0000000_000: alucontrol <= 5'b00000; 
      10'b0100000_000: alucontrol <= 5'b10000; 
      10'b0000000_111: alucontrol <= 5'b00001; 
      10'b0000000_110: alucontrol <= 5'b00010; 
      default:         alucontrol <= 5'bxxxxx;
        endcase
      end

      `OP_I_Arith:   // I-type Arithmetic
      begin
        case(funct3)
      3'b000: alucontrol <= 5'b00000; 
      3'b100: alucontrol <= 5'b00011;
      3'b110: alucontrol <= 5'b00010; 
      3'b111: alucontrol <= 5'b00001;
      default: alucontrol <= 5'bxxxxx;
        endcase
      end

      `OP_I_Load:    // I-type Load (LW, LH, LB...)
      alucontrol <= 5'b00000; 

      `OP_I_JALR:    // I-type Load (JALR)
      alucontrol <= 5'b00000;

      `OP_B:       // B-type Branch (BEQ, BNE, ...)
       alucontrol <= 5'b10000; 

      `OP_S:       // S-type Store (SW, SH, SB)
       alucontrol <= 5'b00000; 

      `OP_U_LUI:    // U-type (LUI)
      alucontrol <= 5'b00000; 
      
      default:
         alucontrol <= 5'bxxxxx;
    endcase
    
endmodule


//
// CPU datapath
//
module datapath(input         clk, reset_n,       // clock and reset signals
                input  [31:0] instD,                // incoming instruction
                input         auipc,               // AUIPC
                input         lui,                 // LUI
                input         regwrite,            // register write
                input         memtoreg,            // memory to register
                input         memwrite,            // memory write
                input         alusrc,              // ALU source
                input  [4:0]  alucontrol,          // ALU control signal
                input         branch,              // branch
                input         jal,                 // JAL
                input         jalr,                // JALR
                output [31:0] pc,              // program counter
                output        MemWren,
                output [31:0] Memaddr,              // ALU output
                output [31:0] MemWdata,            // data to write to memory
                input  [31:0] MemRdata,            // data read from memory
                /********** TODO **********/
                // inout for hazard unit
                // forwarding selectors
                input  [1:0]  fw1E,
                input  [1:0]  fw2E,
                input  [1:0]  fw3E,

                input stall,
                // register numbers for hazard detection
                output [4:0] rs1D,
                output [4:0] rs2D,
                output reg [4:0] rdE,

                output reg [4:0] rs1E,
                output reg [4:0] rs2E,
                output reg [4:0] rdM,
                output reg [4:0] rdW, 

                output reg regwriteM,
                output reg regwriteW,

                output reg memtoregE,

                output pcsrcE
                );

  wire [4:0]  rs1, rs2, rd;                        // register addresses
  wire [2:0]  funct3;                              // funct3
  wire [31:0] rs1_data, rs2_data;                  // data read from registers
  reg  [31:0] rd_data;                             // data to write to register
  wire [20:1] jal_imm;                             // JAL immediate
  wire [31:0] se_jal_imm;                          // sign-extended JAL immediate
  wire [12:1] jalr_imm;                            // JALR immediate
  wire [31:0] se_jalr_imm;                         // sign-extended JALR immediate
  wire [12:1] br_imm;                              // branch immediate
  wire [31:0] se_br_imm;                           // sign-extended branch immediate
  wire [31:0] se_imm_itype;                        // sign-extended I-type immediate
  wire [31:0] se_imm_stype;                        // sign-extended S-type immediate
  wire [31:0] auipc_lui_imm;                       // AUIPC and LUI immediate
  reg  [31:0] alusrc1;                             // 1st source to ALU
  reg  [31:0] alusrc2;                             // 2nd source to ALU
  wire [31:0] branch_dest, jal_dest, jalr_dest;      // branch, jal, jalr destinations
  wire          Nflag, Zflag, Cflag, Vflag;           
  wire          f3beq, f3bne, f3blt, f3bgeu;          // funct3 for branch
  wire          beq_taken;                            // branch taken (BEQ)
  wire          bne_taken;                            // branch taken (BNE)
  wire           bgeu_taken;                           // branch taken (BGEU)
  wire          blt_taken;                            // branch taken (BLT)

  reg  [31:0] pcFi;
  reg  [31:0] pcF;
  reg  [31:0] pcD;
  wire [31:0] pcplus4F;
  reg  [31:0] pcplus4D;
  
  wire [4:0]   rdD;


  reg         jalE;
  reg         jalrE;
  reg         branchE;
  reg         auipcE;
  reg         luiE;
  reg         alusrcE;
  reg         memwriteE;
  reg  [4:0]  alucontrolE;
  reg         regwriteE;

  reg  [31:0] rs1_dataE;
  reg  [31:0] rs2_dataE;
  
  reg  [31:0] se_imm_itypeE;
  reg  [31:0] se_imm_stypeE;
  reg  [31:0] auipc_lui_immE;
  
  reg  [31:0] instE;

  reg  [31:0] branch_destE;
  reg  [31:0] jal_destE;
  reg  [31:0] jalr_destE;

  reg  [31:0] pcE;
  reg  [31:0] pcplus4E;

  reg  [31:0] alusrcfw1;
  reg  [31:0] alusrcfw2;
  wire [31:0] memwrite_dataE;

  wire [31:0] aluout;
  reg  [31:0] pc_target;

  reg         jalM;
  reg         jalrM;
  reg         memtoregM;

  reg  [31:0] aluoutM;
  reg  [31:0] pcplus4M;
  reg         memwriteM;
  reg  [31:0] memwrite_dataM;

  reg         jalW;
  reg         jalrW;
  reg         memtoregW;

  reg  [31:0] MemRdataW;
  reg  [31:0] aluoutW;
  reg  [31:0] pcplus4W;

  reg [31:0] se_jalr_imm_temp;

  /********** TODO **********/
  // Add reg or wire if you need


   // fw3E (forward)
   always@(*)
   begin
    /********** TODO **********/
    // Last step for the assignment
    // use fw3E
   end

  
  // =======================================================
  // Instruction Fetch (Fetch)
  // =======================================================


  // pc before flip flop
  // pcFi determines the next value of the Program Counter.
   always@(*)
   begin
      /********** TODO **********/
      // code for pcFi
      // pcFi should be connected with next pc
      // Stall. If hazard unit detects load-use hazard, keep current PC.
      if (stall) 
        pcFi = pc;
      // Branch/Jump Taken. If a branch is taken in Execute stage, update PC to target.
      else if (pcsrcE)
        pcFi = pc_target;
      // Normal execution PC = PC + 4
      else
        pcFi = pcplus4F;
   end

  // pc ff (flip flop)
  always@(negedge clk, negedge reset_n)
  begin
    if (!reset_n) begin
        pcF <= 'd0;
        /********** TODO **********/
        // pcF <= pcFi;
      end
    else begin
      // Update PC on clock edge
        pcF <= pcFi;
    end
  end

  assign pc = pcF;  // pc -> instruction memory address

  assign pcplus4F = pcF + 4;

  // ff (pc Fetch -> Decode)
  // IF/ID Pipeline Register (Fetch -> Decode)
  always@(negedge clk, negedge reset_n)
  begin
    if (!reset_n) begin
        pcD <= 'd0;
        pcplus4D <= 'd0;
      end
    else if (!stall) begin
        // Update only if NOT stalled. 
        // If stalled, we keep the old PC_D to re-decode the same instruction.
        pcD      <= pcF;
        pcplus4D <= pcplus4F;
    end
    else begin
        // Keep current state during stall
        pcD <= pcD;
        pcplus4D <= pcplus4D;
    end
  end

  // =======================================================
  // Register Fetch (Decode)
  // =======================================================

  // ======================== Register ========================
  assign rs1 = instD[19:15];    
  assign rs2 = instD[24:20];    
  assign rdD = instD[11:7];
  assign rs1D = rs1;
  assign rs2D = rs2;

  regfile i_regfile(
    .clk      (clk),
    .we         (regwriteW), // Write Enable comes from Writeback stage
    .rs1      (rs1),
    .rs2      (rs2),
    .rd         (rdW), // Write Address comes from Writeback stage
    .rd_data   (rd_data), // Write Data comes from Writeback stage
    .rs1_data   (rs1_data),
    .rs2_data   (rs2_data));

  // ======================== Imm (Extend) ========================
  assign jal_imm[20:1] = {instD[31],instD[19:12],instD[20],instD[30:21]};
  assign se_jal_imm[31:0] = {{11{jal_imm[20]}},jal_imm[20:1],1'b0};
  
  assign jalr_imm[12:1] = {instD[31:20]};
  assign se_jalr_imm[31:0] = {{19{jalr_imm[12]}},jalr_imm[12:1],1'b0};

  assign br_imm[12:1] = {instD[31],instD[7],instD[30:25],instD[11:8]};
  assign se_br_imm[31:0] = {{19{br_imm[12]}},br_imm[12:1],1'b0};

  assign se_imm_itype[31:0] = {{20{instD[31]}},instD[31:20]};
  assign se_imm_stype[31:0] = {{20{instD[31]}},instD[31:25],instD[11:7]};
  assign auipc_lui_imm[31:0] = {instD[31:12],12'b0};

  assign branch_dest = (pcD + se_br_imm);
  assign jal_dest     = (pcD + se_jal_imm);
  // assign jalr_dest   = rs1_data + se_jalr_imm;

  // ======================== ff ========================
  // ID/EX Pipeline Register (Decode -> Execute)
  always@(negedge clk, negedge reset_n)
  begin
    if (!reset_n) begin
      jalE <= 'd0;
      jalrE <= 'd0;
      branchE <= 'd0;
      auipcE <= 'd0;
      luiE <= 'd0;
      alusrcE <= 'd0;
      memwriteE <= 'd0;
      alucontrolE <= 'd0;
      memtoregE <= 'd0;
      rdE <= 'd0;
      regwriteE <= 'd0;

      rs1_dataE <= 'd0;
      rs2_dataE <= 'd0;

      se_imm_itypeE <= 'd0;
      se_imm_stypeE <= 'd0;
      auipc_lui_immE <= 'd0;

      instE <= 'd0;

      branch_destE <= 'd0;
      jal_destE <= 'd0;
      // jalr_destE <= 'd0;
      se_jalr_imm_temp <= 'd0;

      pcE <= 'd0;
      pcplus4E <= 'd0;

      rs1E <= 'd0;
      rs2E <= 'd0;
    end
    else if (stall || pcsrcE) begin
      // FLUSH Logic:
      // 1. Stall: If stalling, we insert a "bubble" (NOP) into Execute.
      // 2. pcsrcE: If branch taken, we flush the instruction currently in Decode.
      jalE <= 'd0;
      jalrE <= 'd0;
      branchE <= 'd0;
      auipcE <= 'd0;
      luiE <= 'd0;
      alusrcE <= 'd0;
      memwriteE <= 'd0;
      alucontrolE <= 'd0;
      memtoregE <= 'd0;
      rdE <= 'd0;
      regwriteE <= 'd0;

      rs1_dataE <= 'd0;
      rs2_dataE <= 'd0;

      se_imm_itypeE <= 'd0;
      se_imm_stypeE <= 'd0;
      auipc_lui_immE <= 'd0;

      instE <= 'd0;

      branch_destE <= 'd0;
      jal_destE <= 'd0;
      // jalr_destE <= 'd0;
      // do not jump
      se_jalr_imm_temp <= 'd0;

      pcE <= 'd0;
      pcplus4E <= 'd0;

      rs1E <= 'd0;
      rs2E <= 'd0;
    end
    else begin
      // Normal Operation: Pass signals to Execute stage
      jalE <= jal;
      jalrE <= jalr;
      branchE <= branch;
      auipcE <= auipc;
      luiE <= lui;
      alusrcE <= alusrc;
      memwriteE <= memwrite;
      alucontrolE <= alucontrol;
      memtoregE <= memtoreg;
      rdE <= rdD;
      regwriteE <= regwrite;

      rs1_dataE <= rs1_data;
      rs2_dataE <= rs2_data;

      se_imm_itypeE <= se_imm_itype;
      se_imm_stypeE <= se_imm_stype;
      auipc_lui_immE <= auipc_lui_imm;

      instE <= instD;

      branch_destE <= branch_dest;
      jal_destE <= jal_dest;
      // jalr_destE <= jalr_dest;
      // store immediate value to next stage
      se_jalr_imm_temp <= se_jalr_imm;

      pcE <= pcD;
      pcplus4E <= pcplus4D;

      rs1E <= rs1D;
      rs2E <= rs2D;
    end
  end

  // =======================================================
  // Execute
  // =======================================================
  
  // ======================== ALU ========================
   // 1st source to rs1_dataE (forward)
   always@(*)
   begin
    /********** TODO **********/
    // use fw1E
    // if (xx) alusrcfw1[31:0] = xx;
    // ...

    // Case 01: Forward from MEM stage.
    // The value needed is currently being computed or is PC+4 (for JAL/JALR) in MEM stage.
    if (fw1E[0]) begin
        if     (jalM | jalrM) alusrcfw1[31:0]= pcplus4M; // Link Register (PC+4)
        else   alusrcfw1[31:0] = aluoutM; // ALU Result
    end
    // Case 10: Forward from WB stage.
    // The value needed is waiting to be written back in the WB stage.
    else if (fw1E[1]) begin 
        alusrcfw1[31:0] = rd_data; // This is the value at the end of WB mux
    end
    // Case 00: No Forwarding.
    // Use the value read from the register file in ID stage.
    else begin
        alusrcfw1[31:0] = rs1_dataE;
    end
   end
   
   // 1st source to ALU (alusrc1)
   // Final ALU Source 1 Selection
   always@(*)
   begin
      if      (auipcE) alusrc1[31:0] = pcE; // AUIPC uses PC
      else if (luiE)   alusrc1[31:0] = 32'b0; // LUI adds 0 to immediate
      else             alusrc1[31:0] = alusrcfw1; // Regular ops use RS1 (or forwarded val)
   end
   
   // 2nd source to rs2_dataE (forward)
   always@(*)
   begin
    /********** TODO **********/
    // use fw2E
    // if (xx) alusrcfw2[31:0] = xx;
    // ...
    // Case 01: Forward from MEM stage
    if (fw2E[0]) begin
        if     (jalM | jalrM) alusrcfw2[31:0]= pcplus4M;
        else   alusrcfw2[31:0] = aluoutM;
    end
    // Case 10: Forward from WB stage
    else if (fw2E[1]) begin 
        alusrcfw2[31:0] = rd_data;
    end
    // Case 00: No Forwarding
    else begin
        alusrcfw2[31:0] = rs2_dataE;
    end
   end

  // For Store instructions, the data to be written is the value of RS2
  assign memwrite_dataE = alusrcfw2;

   // 2nd source to ALU (alusrc2)
   always@(*)
   begin
      if       (auipcE | luiE)      alusrc2[31:0] = auipc_lui_immE[31:0]; // Upper Imms
      else if (alusrcE & memwriteE) alusrc2[31:0] = se_imm_stypeE[31:0]; // Store Imm
      else if (alusrcE)             alusrc2[31:0] = se_imm_itypeE[31:0]; // I-Type Imm 
      else                          alusrc2[31:0] = alusrcfw2; // Register RS2
   end

  alu i_alu(
   .a         (alusrc1),
   .b         (alusrc2),
   .alucont   (alucontrolE),
   .result      (aluout),
   .N         (Nflag),    // Negative flag
   .Z         (Zflag),    // Zero flag
   .C         (Cflag),    // Carry flag
   .V         (Vflag));   // Overflow flag

  // ======================== PC ========================
  assign funct3 = instE[14:12]; 
  assign f3beq = (funct3 == 3'b000);    
  assign f3bne = (funct3 == 3'b001);    
  assign f3blt = (funct3 == 3'b100);    
  assign f3bgeu = (funct3 == 3'b111); 
  
  assign beq_taken  =  branchE & f3beq & Zflag;
  assign bne_taken  =  branchE & f3bne & ~Zflag;
  assign blt_taken  =  branchE & f3blt & (Nflag != Vflag); // Signed comparison
  assign bgeu_taken =  branchE & f3bgeu & Cflag; // Unsigned comparison

  always@(*)
  begin
      if (beq_taken | bne_taken | blt_taken | bgeu_taken) 
         pc_target <= branch_destE; // Branch Target
      else if (jalE)       
         pc_target <= jal_destE; // JAL Target
      else if (jalrE)       
         pc_target <= alusrcfw1 + se_jalr_imm_temp; // JALR Target (RS1 + Imm)
    else
      pc_target = 'd0;
   end

  // ======================== ff ========================
  // EX/MEM Pipeline Register (Execute -> Memory)
  always@(negedge clk, negedge reset_n)
  begin
    if (!reset_n) begin
      jalM <= 'd0;
      jalrM <= 'd0;
      memtoregM <= 'd0;
      rdM <= 'd0;
      regwriteM <= 'd0;
      
      aluoutM <= 'd0;
      pcplus4M <= 'd0;
      memwriteM <= 'd0;
    end
    else begin
      jalM <= jalE;
      jalrM <= jalrE;
      memtoregM <= memtoregE;
      rdM <= rdE;
      regwriteM <= regwriteE;
      
      aluoutM <= aluout;
      pcplus4M <= pcplus4E;
      memwriteM <= memwriteE;
      memwrite_dataM <= memwrite_dataE;
    end
  end

  // =======================================================
  // Data Memory
  // =======================================================

  // Outputs to Data Memory
  assign Memaddr = aluoutM; // Address is ALU Result
  assign MemWren = memwriteM; // Write Enable
  assign MemWdata = memwrite_dataM; // Data to write

  // ======================== ff ========================
  // MEM/WB Pipeline Register (Memory -> Writeback)
  always@(negedge clk, negedge reset_n)
  begin
    if (!reset_n) begin
      jalW <= 'd0;
      jalrW <= 'd0;
      memtoregW <= 'd0;
      rdW <= 'd0;
      regwriteW <= 'd0;
      
      MemRdataW <= 'd0;
      aluoutW <= 'd0;
      pcplus4W <= 'd0;
    end
    else begin
      jalW <= jalM;
      jalrW <= jalrM;
      memtoregW <= memtoregM;
      rdW <= rdM;
      regwriteW <= regwriteM;
      
      MemRdataW <= MemRdata;
      aluoutW <= aluoutM;
      pcplus4W <= pcplus4M;
    end
  end

  // =======================================================
  // Write Back
  // =======================================================

  // Data selection for writing to RF
   always@(*)
   begin
      if       (jalW | jalrW) rd_data[31:0] = pcplus4W; // Link Register (Return Address)
      else if (memtoregW)    rd_data[31:0] = MemRdataW; // Load Data
      else             rd_data[31:0] = aluoutW; // ALU Result
   end

  // pcsrcE: The global signal that tells IF stage to branch and flush instructions
  assign pcsrcE = beq_taken | bne_taken | blt_taken | bgeu_taken | jalE | jalrE;

  // ======================== Hazard unit pin ========================
  /********** TODO **********/
  // inout for hazard unit
  // assign xx = xx;
  // assign xx = xx;

  
endmodule


// =======================================================
// Hazard Unit
// =======================================================
module hazard(
  /********** TODO **********/
  // Input
  input clk,
  input reset_n, 

  // Register numbers from Decode stage 
  input [4:0] rs1D,
  input [4:0] rs2D,

  // Register destination of EX stage instruction 
  input [4:0] rdE,

  // Register numbers in EX stage 
  input [4:0] rs1E,
  input [4:0] rs2E,

  // Register numbers in MEM and WB stages
  input [4:0] rdM,
  input [4:0] rdW, 

  // Write-enable signals for MEM and WB stage instructions
  input regwriteM,
  input regwriteW,

  // Whether EX stage instruction is a load (MemToReg)
  input memtoregE,

  // Output
  // Forwarding control signals (2-bit each)
  //   fwX[0] = forward from MEM stage
  //   fwX[1] = forward from WB stage
  output reg [1:0] fw1E,
  output reg [1:0] fw2E,
  output reg [1:0] fw3E,

  // Stall signal (1 = stall IF/ID)
  output reg stall

);

  /********** TODO **********/
  // forwarding logic
  // stall and flushe
  always @(*) begin
      // Default values for normal flow
      if (!reset_n) begin
        stall = 'd0;
        fw1E = 'd0;
        fw2E = 'd0;
      end
      else begin
        // -----------------------------
        // 1) Load-Use Hazard Detection
        // -----------------------------
        // A stall is needed when:
        //   - The EX stage instruction is a load (memtoregE = 1)
        //   - ID stage instruction wants to use EX.rd (rs1D or rs2D matches rdE)
        // access 
        //   (MEM stage). Forwarding cannot supply the load data to the next 
        //   instruction in the EX stage. Thus, pipeline must be stalled.
        // -----------------------------
        stall = (rdE != 5'b0) && (rdE == rs1D || rdE == rs2D) && memtoregE;

        // -----------------------------
        // 2) Forwarding to EX operand 1 (rs1E)
        // -----------------------------
        // Priority:
        //   (1) MEM → EX forwarding  (fw1E = 01)
        //   (2) WB → EX forwarding   (fw1E = 10)
        //
        // Conditions:
        //   - Stage must be writing (regwriteM / regwriteW)
        //   - Destination register must match source register
        //   - Must not forward x0 (rd != 0)
        // -----------------------------
        fw1E[0] = (rdM == rs1E) && (rdM != 5'b0) && regwriteM;
        fw1E[1] = (rdW == rs1E) && (rdW != 5'b0) && regwriteW;

        // -----------------------------
        // 3) Forwarding to EX operand 2 (rs2E)
        // -----------------------------
        fw2E[0] = (rdM == rs2E) && (rdM != 5'b0) && regwriteM;
        fw2E[1] = (rdW == rs2E) && (rdW != 5'b0) && regwriteW;
      end
  end
endmodule
