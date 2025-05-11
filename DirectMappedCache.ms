import CacheTypes;
import CacheHelpers;
import MainMemory;

// ReqStatus (defined in CacheTypes.ms) is used to keep track of the state of the current request
//typedef enum {
//    Ready,         // The cache is ready for a new request
//    Lookup,        // Issued a lookup to tag/data arrays
//    Writeback,     // In main memory access for dirty writeback
//    Fill           // In main memory access for requested data
//} ReqStatus;
//
// Possible flows:
//   HIT: Ready -> Lookup -> Ready
//   MISS, line is clean: Ready -> Lookup -> Fill
//   MISS, line is dirty: Ready -> Lookup -> Writeback -> Fill

// Cache SRAM Synonyms (defined in CacheTypes.ms)
// You may find the following type synonyms helpful to access the tag/data/status arrays
// typedef SRAMReq#(logCacheSets, CacheTag) TagReq;
// typedef SRAMReq#(logCacheSets, Line) DataReq;
// typedef SRAMReq#(logCacheSets, CacheStatus) StatusReq;

// TODO: Complete the implementation of DirectMappedCache
// NOTE: Implementing this module requires about 60 lines of additional code
// (~40-50 lines in rule tick, ~5-15 lines in method data, 1 line in method reqEnabled, 1 line in function isHit;
//  you may want to define an additional function to construct the word to write to the data array on a store,
//  combining the line's current data and the word/half-word/byte that is updated on an Sw/Sh/Sb operation)
module DirectMappedCache(MainMemory mainMem);
    // SRAM arrays. Note that, for a direct-mapped cache,
    // number of cache sets == number of cache lines
    SRAM#(logCacheSets, Line) dataArray;
    SRAM#(logCacheSets, CacheTag) tagArray;
    SRAM#(logCacheSets, CacheStatus) statusArray;
    
    // Registers for holding the current state of the cache and how far along
    // it is in processing a request.
    RegU#(MemReq) curReq;
    Reg#(ReqStatus) state(Ready);
    
    // Hit/miss counters
    Reg#(Word) hits(0);
    Reg#(Word) misses(0);

    input Maybe#(MemReq) req default = Invalid;
    
    // TODO return True if the cache can accept a new request
    method Bool reqEnabled = ((state == Ready) || (state == Lookup && isHit() && isLoad(curReq.op)));

    // TODO return True if the cache is in lookup and it is a hit
    function Bool isHit;
        return (state == Lookup) && (fromMaybe(?, statusArray.data) != NotValid) && (fromMaybe(?, tagArray.data) == getTag(curReq.addr));
    endfunction

    rule tick;
        if (state == Ready && isValid(req)) begin
            // TODO Your code here 
            // $display("Current state: Ready");
            let newReq = fromMaybe(?, req);
            CacheIndex index = getIndex(newReq.addr);
            
            curReq <= newReq;
            state <= Lookup;
            
            dataArray.req = Valid(DataReq{addr: index, write: False});
            tagArray.req = Valid(TagReq{addr: index, write: False});
            statusArray.req = Valid(StatusReq{addr: index, write: False});
        end else if (state == Lookup) begin
            // TODO Your code here
            // $display("Current state: Lookup %d, %d", fromMaybe(?, tagArray.data), getTag(curReq.addr));
            if (isHit()) begin
                // $display("hit");
                hits <= hits + 1;
                CacheIndex index = getIndex(curReq.addr);
                Line line = fromMaybe(?, dataArray.data);
                WordOffset offset = getWordOffset(curReq.addr);

                if (isStore(curReq.op)) begin
                    Word newWord = getStoreData(line[offset], curReq.data, getByteOffset(curReq.addr), curReq.op);
                    line[offset] = newWord;
                    dataArray.req = Valid(DataReq{addr: index, data: line, write: True});
                    statusArray.req = Valid(StatusReq{addr: index, data: Dirty, write: True});
                    tagArray.req = Valid(TagReq{addr: index, write: True, data: getTag(curReq.addr)});
                end 
                if (isLoad(curReq.op) && isValid(req)) begin
                    let newReq = fromMaybe(?, req);
                    CacheIndex index = getIndex(newReq.addr);
                    curReq <= newReq;
                    dataArray.req = Valid(DataReq{addr: index, write: False});
                    tagArray.req = Valid(TagReq{addr: index, write: False});
                    statusArray.req = Valid(StatusReq{addr: index, write: False});
                end else state <= Ready;
            end else if (fromMaybe(?, statusArray.data) != Dirty) begin
                // $display("clean");
                LineReq memReq = LineReq{lineAddr: getLineAddr(curReq.addr), write: False};
                mainMem.req = Valid(memReq);
                state <= Fill;
                misses <= misses + 1;
            end else if (fromMaybe(?, statusArray.data) == Dirty) begin
                // $display("dirty");
                LineAddr writebackAddr = {fromMaybe(?, tagArray.data), getIndex(curReq.addr)}; 
                LineReq memReq = LineReq{lineAddr: writebackAddr, write: True, data: fromMaybe(?, dataArray.data)};
                mainMem.req = Valid(memReq);
                state <= Writeback;
                misses <= misses + 1;
            end
        end else if (state == Writeback && mainMem.reqEnabled) begin
            // TODO Your code here
            // $display("Current state: writeback");
            LineReq memReq = LineReq{lineAddr: getLineAddr(curReq.addr), write: False};
            mainMem.req = Valid(memReq);
            state <= Fill;
        end else if (state == Fill && isValid(mainMem.data)) begin
            // // TODO Your code here
            // $display("Current state: fill");
            CacheIndex index = getIndex(curReq.addr);
            Line line = fromMaybe(?, mainMem.data);
            WordOffset offset = getWordOffset(curReq.addr);
            CacheStatus status = Clean;

            if (isStore(curReq.op)) begin
                Word newWord = getStoreData(line[offset], curReq.data, getByteOffset(curReq.addr), curReq.op);
                line[offset] = newWord;
                status = Dirty;
            end 
            dataArray.req = Valid(DataReq{addr: index, data: line, write: True});
            statusArray.req = Valid(StatusReq{addr: index, data: status, write: True});
            tagArray.req = Valid(TagReq{addr: index, write: True, data: getTag(curReq.addr)});
            state <= Ready;
        end
    endrule

    method Maybe#(Word) data;
        // This method should return a Valid output in only two cases:
        // 1. On a load hit (it is a hit, and isLoad(curReq.op)).
        // 2. On a fill for a load request (we're in the Fill state,
        //    mainMem.data is valid, and isLoad(curReq.op)).
        // In all other cases, the output should be Invalid.
        //
        // This method should handle sub-word loads, producing the right 32-bit
        // output to store on a register from the word read from the cache.
        //
        // NOTE: You should be checking the above conditions explicitly in
        //    THIS method so you can return data as soon as possible.
        //    DO NOT place your output into a register in the rule and then
        //    simply return that register here.

        // This function should take about 5-15 lines of code to implement.
        // TODO Your code here.
        Maybe#(Word) result = Invalid;
        WordOffset offset = getWordOffset(curReq.addr);
        if (isHit() && isLoad(curReq.op)) begin
            Line line = fromMaybe(?, dataArray.data);
            result = Valid(getLoadData(line[offset], getByteOffset(curReq.addr), curReq.op));
        end else if (state == Fill && isValid(mainMem.data) && isLoad(curReq.op)) begin
            Line line = fromMaybe(?, mainMem.data);
            result = Valid(getLoadData(line[offset], getByteOffset(curReq.addr), curReq.op));
        end
        return result;
    endmethod

    method Bit#(32) getHits = hits;
    method Bit#(32) getMisses = misses;
endmodule
