import ProcTypes;
import ALU;
import RegisterFile;
import Decode;
import Execute;

// MainMemory includes the MainMemory port
// and the SingleCycleMemory modules
import MainMemory;

// Exercise 3: Select which cache(s) to import
import DirectMappedCache;
import TwoWayCache;

// Types associated with the Fetch stage
typedef enum {
    Dequeue, // Consume instruction at the f2d output, if any
    Stall, // Do not consume instruction at f2d
    Redirect  // Redirect fetch to another PC, annulling any fetched instructions
} FetchAction;

typedef struct {
    FetchAction fetchAction;
    Word redirectPc;  // PC to fetch from, used only if fetchAction is Redirect
} FetchInput;


typedef struct {
    Word pc;
    Word inst;
} F2D;

typedef struct {
    Word pc;
    DecodedInst dInst;
    Word rVal1;
    Word rVal2;
    // Add anything you need
} D2E;

typedef struct {
    Word pc;
    IType iType;
    Maybe#(RIndx) dst;
    Word data;
    PackMul products;
    // Add anything you need
} E2W;

typedef struct {
    Bit#(32) p0;
    Bit#(32) p1;
    Bit#(32) p2;
    Bit#(32) p3;
} PackMul;


// Fetch stage, including pc and instruction memory/cache
// 
// See handout for the structure of the recommended Fetch stage. 
//
// Implementing this module is optional: you can place the fetch logic and
// iMem/iCache inside the processor instead. We recommend you use a separate
// module to ease debugging.
module Fetch;
    Reg#(Word) pc(0);

    // Execise 3: uncomment this declaration
    // Extra bit of state to deal with interaction between iCache misses and annulments
    // For more details, see handout, Part 3.2, final bulletpoint
    Reg#(Bool) ignoreInstr(False);

    // Single-cycle Instruction Memory
    // Exercise 3: comment this declaration out
    // SingleCycleMemory iMem;
    
    // Line-based Main Memory to use with caches
    // Exercise 3: uncomment this declaration
    MainMemory iMem;

    // Exercise 3: choose which type of iCache to use
    DirectMappedCache iCache(iMem);
    // TwoWayCache iCache(iMem);

    input FetchInput in;

    // Exercise 3: Modify to use iCache instead
    method Maybe#(F2D) f2d = (isValid(iCache.data) && !ignoreInstr)?
        Valid(F2D{pc: pc, inst: fromMaybe(?, iCache.data)}) : Invalid;

    rule fetch;
        // Fetch instructions from iMem/iCache and update PC according to in.
        Word pcVal = pc;
        Bool ignore = False;
        Maybe#(MemReq) req = Invalid;
        if (isValid(iCache.data) && !iCache.reqEnabled) begin
            case (in.fetchAction) 
                Dequeue: pcVal = pcVal + 4;
                Redirect: begin
                    pcVal = in.redirectPc;
                    ignore = True;
                end
            endcase
        end else if (!isValid(iCache.data) && !iCache.reqEnabled) begin
            case (in.fetchAction) 
                Redirect: begin
                    pcVal = in.redirectPc;
                    ignore = True;
                end
            endcase
        end else begin
            case (in.fetchAction) 
                Dequeue: pcVal = pcVal + 4;
                Redirect: begin
                    pcVal = in.redirectPc;
                    ignore = True;
                end
            endcase
            req = Valid(MemReq {op: Lw, addr: pcVal, data: 0});
        end 
        pc <= pcVal;
        if (ignore) begin
            ignoreInstr <= True;
        end else if (isValid(iCache.data)) begin
            ignoreInstr <= False;
        end
        iCache.req = req;

    endrule

    // Used only for pipeline debugging; you should not use this method
    // elsewhere in your code (assume the fetch stage can run ahead)
    method Word getPc = pc; 
endmodule


module Processor;
    Fetch fetch;

    RegisterFile rf;

    // Single-cycle data memory
    // Exercise 3: comment this declaration out
    // SingleCycleMemory dMem;

    // Line-based Main Memory to use with caches
    // Exercise 3: uncomment this declaration
    MainMemory dMem;

    // Exercise 3: choose which type of data cache to use
    // NOTE: The CacheWrapper#() type of the dCache is critical, as it is used
    // for detecting that the program has finished running
    //CacheWrapper#(DirectMappedCache) dCache(dMem);
    CacheWrapper#(TwoWayCache) dCache(dMem);

    // Pipeline Registers
    Reg#(Maybe#(D2E)) d2e(Invalid);
    Reg#(Maybe#(E2W)) e2w(Invalid);

    // Performance counters
    // These are used in the processor rule for debugging help, by tracking the
    // cycles and instructions completed. They are not needed for correctness
    // and you may remove them, but doing so is unlikely to reduce cycle time.
    Reg#(Bit#(32)) cycle(0);
    Reg#(Bit#(32)) instrs(0);

    rule tick;
        //////////////////////
        // Debugging Helper //
        //////////////////////
        cycle <= cycle + 1;
        // Uncomment the code below to print pipeline state each cycle
     
        // $write("[%d] F|D|E|W PCs: ", cycle);
        // $write("%x|", fetch.getPc);
        // if (isValid(fetch.f2d)) $write("%x|", fromMaybe(?, fetch.f2d).pc); else $write("%8s|", "NOP");
        // if (isValid(d2e)) $write("%x|", fromMaybe(?, d2e).pc); else $write("%8s|", "NOP");
        // if (isValid(e2w)) $write("%x", fromMaybe(?, e2w).pc); else $write("%8s", "NOP");
        // $display("  instrs: %d", instrs);
        

        /////////////////////
        // Writeback Stage //
        /////////////////////
        // Signals used by decode to handle data hazards
        RIndx dstW = 0;
        Maybe#(Word) dataW = Invalid;

        // Exercise 3:
        // Signal for dCache-induced stalls
        Bool dDataStall = False;
        if (isValid(e2w)) begin
            

            let e2w_v = fromMaybe(?, e2w);
            
            //////////////////////////
            // TODO: Your code here //
            //////////////////////////
            if (e2w_v.iType == LOAD) begin
                // TODO: Load from data memory (dMem) if the instruction requires it
                // $display("valid data %d, pc %h, %h", isValid(dCache.data), e2w_v.pc, fromMaybe(?, dCache.data));
                if (!isValid(dCache.data)) begin
                    dDataStall = True;
                end else begin
                    e2w_v.data = fromMaybe(?, dCache.data);
                end
            end 

            if (e2w_v.iType == PACKMUL) begin
                PackMul products = e2w_v.products;
                e2w_v.data = fastAdd#(32)(signExtend(fastAdd#(32)(products.p0, products.p1, 0)), signExtend(fastAdd#(32)(products.p2, products.p3, 0)), 0);
            end 

            // $display("ddata stall, %d", dDataStall);
            if (!dDataStall) begin
                if (isValid(e2w_v.dst)) begin
                    // TODO: Write to a register if the instruction requires it
                    rf.wr = Valid(RegWriteArgs{index: fromMaybe(?, e2w_v.dst), data: e2w_v.data});
                    dstW = fromMaybe(?, e2w_v.dst);
                    dataW = Valid(e2w_v.data);
                end

                // Count every instruction that leaves the writeback stage
                // (for debugging help)
                instrs <= instrs + 1;
            end
            // $display("WRITEBACK: dst = %0d, data = 0x%08x", e2w_v.dst, e2w_v.data);
            // BEGIN: DO NOT REMOVE OR MODIFY THIS CODE
            // If unsupported instruction, stops simulation and print the state of the processor
            // if (e2w_v.iType == Unsupported) begin
            //     $display("Reached unsupported instruction");
            //     $display("Dumping the state of the processor");
            //     $display("pc = 0x%x", e2w_v.pc);
            //     $display(rf.fshow);
            //     $display("Quitting simulation.");
            //     $finish;
            // end
            // END: DO NOT REMOVE OR MODIFY THIS CODE
        end

        ///////////////////
        // Execute Stage //
        ///////////////////
        // Signals used to handle mispredictions
        Bool annul = False;
        Word redirectPc = ?;

        // Signals used by decode to handle data hazards
        RIndx dstE = 0;
        Maybe#(Word) dataE = Invalid;

        // Exercise 3:
        // Signal for dCache-induced stalls
        Bool dReqStall = False;
        Bool stored = False;
        if (isValid(d2e)) begin
            let d2e_v = fromMaybe(?, d2e);

            //////////////////////////
            // TODO: Your code here //
            //////////////////////////
            ExecInst eInst = execute(d2e_v.dInst, d2e_v.rVal1, d2e_v.rVal2, d2e_v.pc);
            if (eInst.nextPc != d2e_v.pc + 4) begin
                annul = True;
                redirectPc = eInst.nextPc;
            end

            if (eInst.iType == LOAD || eInst.iType == STORE) begin
                // TODO: Load from data memory (dMem) if the instruction requires it
                if (dCache.reqEnabled) begin
                    // $display("req sent, %h, %d", eInst.addr, dDataStall);
                    dCache.req = Valid(MemReq{op: eInst.memFunc, addr: eInst.addr, data: eInst.data});
                end else begin
                    dReqStall = True;
                end
                stored = eInst.iType == STORE;
            end 
            // $display("dreqstall, %d at addr %h", dReqStall, d2e_v.pc);
            if (!dReqStall && !dDataStall) begin

                PackMul products = PackMul{p0: 0, p1: 0, p2: 0, p3: 0};
                if (eInst.iType == PACKMUL) begin
                    Bit#(16) a0 = zeroExtend(d2e_v.rVal1[ 7: 0]) ;
                    Bit#(16) a1 = zeroExtend(d2e_v.rVal1[15: 8]) ;
                    Bit#(16) a2 = zeroExtend(d2e_v.rVal1[23:16]) ;
                    Bit#(16) a3 = zeroExtend(d2e_v.rVal1[31:24]) ;

                    Bit#(16) b0 = signExtend(d2e_v.rVal2[ 7: 0]) ;
                    Bit#(16) b1 = signExtend(d2e_v.rVal2[15: 8]) ;
                    Bit#(16) b2 = signExtend(d2e_v.rVal2[23:16]) ;
                    Bit#(16) b3 = signExtend(d2e_v.rVal2[31:24]) ;
                    products.p0 = signExtend(a0 * b0);
                    products.p1 = signExtend(a1 * b1);
                    products.p2 = signExtend(a2 * b2);
                    products.p3 = signExtend(a3 * b3);
                end 
                e2w <= Valid(E2W {pc: d2e_v.pc, iType: eInst.iType, dst: eInst.dst, data: eInst.data, products: products});
                dstE = fromMaybe(0, eInst.dst);
                dataE = (eInst.iType != LOAD && eInst.iType != PACKMUL)? Valid(eInst.data) : Invalid;
            end else if (!dDataStall) begin
                e2w <= Invalid;
            end

        end else if (!dDataStall) begin
            e2w <= Invalid;
        end

        //////////////////
        // Decode Stage //
        //////////////////
        // Signal for decode stalls
        Bool hazardStall = False;

        if (isValid(fetch.f2d)) begin
            let f2d_v = fromMaybe(?, fetch.f2d);

            //////////////////////////
            // TODO: Your code here //
            //////////////////////////

            // Decode the instruction
            if (!annul && !dReqStall && !dDataStall) begin
                DecodedInst dInst = decode(f2d_v.inst); // TODO Replace unpack(0) with the correct value

                Word rVal1 = rf.rd1(dInst.src1);
                Word rVal2 = rf.rd2(dInst.src2);
                hazardStall = stored && (dInst.iType == LOAD);
        
                if (dInst.src1 != 0) begin
                    if (dInst.src1 == dstE) begin
                        if (isValid(dataE))  rVal1 = fromMaybe(?, dataE);
                        else                 hazardStall = True;
                    end else if (dInst.src1 == dstW) begin
                        if (isValid(dataW))  rVal1 = fromMaybe(?, dataW);
                        else                 hazardStall = True;
                    end
                end

                if (dInst.src2 != 0) begin
                    if (dInst.src2 == dstE) begin
                        if (isValid(dataE))  rVal2 = fromMaybe(?, dataE);
                        else                 hazardStall = True;
                    end else if (dInst.src2 == dstW) begin
                        if (isValid(dataW))  rVal2 = fromMaybe(?, dataW);
                        else                 hazardStall = True;
                    end
                end
            
                d2e <= hazardStall? Invalid : Valid(D2E{pc:f2d_v.pc, dInst:dInst, rVal1:rVal1, rVal2:rVal2});

            end else if (annul) begin
                d2e <= Invalid;
            end

        end else if (annul || (!dReqStall && !dDataStall)) begin
            d2e <= Invalid;
        end

        ///////////////////////
        // Drive fetch stage //
        ///////////////////////

        // TODO: Change to implement correct stall/annul behavior.
        if (annul) begin
            fetch.in = FetchInput{fetchAction: Redirect, redirectPc: redirectPc};
        end else if (hazardStall || !isValid(fetch.f2d) || dDataStall || dReqStall) begin 
            fetch.in = FetchInput{fetchAction: Stall, redirectPc: ?};
        end else begin
            fetch.in = FetchInput{fetchAction: Dequeue, redirectPc: ?};
        end
    endrule


    // This method gives a non-trivial output that depends on execution so that
    // synth doesn't optimize out the whole processor :)
    method Word getPc = fetch.getPc;
endmodule
