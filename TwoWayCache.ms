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

// TODO: Complete the implementation of TwoWayCache
// NOTE: Implementing this module requires about 20 new lines of code from DirectMappedCache
module TwoWayCache(MainMemory mainMem);
    // SRAM arrays, one element per way (e.g., dataArrays[0] is the data array of way 0).
    Vector#(2, SRAM#(logCacheSets, Line)) dataArrays;
    Vector#(2, SRAM#(logCacheSets, CacheTag)) tagArrays;
    Vector#(2, SRAM#(logCacheSets, CacheStatus)) statusArrays;

    // LRU bits, one per set. We implement it as registers instead of an SRAM
    // array, because with small caches this is just a few bits (e.g., 64), and
    // SRAMs make sense only for larger memories. This also makes the code
    // simpler, and will make the cache easier to pipeline in the future.
    Vector#(cacheSets, RegU#(Bit#(1))) lru;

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

    // TODO return True if the cache is in lookup and it is a hit in this way.
    function Bool isHit;
        return (state == Lookup) && 
        (((fromMaybe(?, statusArrays[0].data) != NotValid) && (fromMaybe(?, tagArrays[0].data) == getTag(curReq.addr))) 
        || ((fromMaybe(?, statusArrays[1].data) != NotValid) && (fromMaybe(?, tagArrays[1].data) == getTag(curReq.addr))));
    endfunction

    rule tick;
        if (state == Ready && isValid(req)) begin
            // TODO Your code here 
            let newReq = fromMaybe(?, req);
            CacheIndex index = getIndex(newReq.addr);
            
            curReq <= newReq;
            state <= Lookup;
            // $display("req received, %h", curReq.addr);
            dataArrays[0].req = Valid(DataReq{addr: index, write: False});
            tagArrays[0].req = Valid(TagReq{addr: index, write: False});
            statusArrays[0].req = Valid(StatusReq{addr: index, write: False});
            dataArrays[1].req = Valid(DataReq{addr: index, write: False});
            tagArrays[1].req = Valid(TagReq{addr: index, write: False});
            statusArrays[1].req = Valid(StatusReq{addr: index, write: False});
        end else if (state == Lookup) begin
            // TODO Your code here
            if (isHit()) begin
                Bit#(1) way = (fromMaybe(?, statusArrays[0].data) != NotValid) && (fromMaybe(?, tagArrays[0].data) == getTag(curReq.addr))? 0 : 1;
                hits <= hits + 1;
                CacheIndex index = getIndex(curReq.addr);
                Line line = fromMaybe(?, dataArrays[way].data);
                WordOffset offset = getWordOffset(curReq.addr);
                lru[index] <= 1 - way;
                // $display("load hit! %x %x", curReq.addr, fromMaybe(?, req).addr);
                if (isStore(curReq.op)) begin
                    Word newWord = getStoreData(line[offset], curReq.data, getByteOffset(curReq.addr), curReq.op);
                    line[offset] = newWord;
                    dataArrays[way].req = Valid(DataReq{addr: index, data: line, write: True});
                    statusArrays[way].req = Valid(StatusReq{addr: index, data: Dirty, write: True});
                    tagArrays[way].req = Valid(TagReq{addr: index, write: True, data: getTag(curReq.addr)});
                end 
                if (isLoad(curReq.op) && isValid(req)) begin
                    let newReq = fromMaybe(?, req);
                    CacheIndex newIndex = getIndex(newReq.addr);
                    
                    curReq <= newReq;
                    
                    dataArrays[0].req = Valid(DataReq{addr: newIndex, write: False});
                    tagArrays[0].req = Valid(TagReq{addr: newIndex, write: False});
                    statusArrays[0].req = Valid(StatusReq{addr: newIndex, write: False});
                    dataArrays[1].req = Valid(DataReq{addr: newIndex, write: False});
                    tagArrays[1].req = Valid(TagReq{addr: newIndex, write: False});
                    statusArrays[1].req = Valid(StatusReq{addr: newIndex, write: False});
                end else begin
                    state <= Ready;
                end
                
            end else if (fromMaybe(?, statusArrays[lru[getIndex(curReq.addr)]].data) != Dirty) begin
                LineReq memReq = LineReq{lineAddr: getLineAddr(curReq.addr), write: False};
                mainMem.req = Valid(memReq);
                state <= Fill;
                misses <= misses + 1;
                // $display("clean miss %h", curReq.addr);
            end else if (fromMaybe(?, statusArrays[lru[getIndex(curReq.addr)]].data) == Dirty) begin
                LineAddr writebackAddr = {fromMaybe(?, tagArrays[lru[getIndex(curReq.addr)]].data), getIndex(curReq.addr)}; 
                LineReq memReq = LineReq{lineAddr: writebackAddr, write: True, data: fromMaybe(?, dataArrays[lru[getIndex(curReq.addr)]].data)};
                mainMem.req = Valid(memReq);
                state <= Writeback;
                misses <= misses + 1;
                // $display("dirty miss %h", curReq.addr);
            end 
        end else if (state == Writeback && mainMem.reqEnabled) begin
            // TODO Your code here 
            LineReq memReq = LineReq{lineAddr: getLineAddr(curReq.addr), write: False};
            mainMem.req = Valid(memReq);
            state <= Fill;
            // $display("writeback, %h", curReq.addr);
        end else if (state == Fill && isValid(mainMem.data)) begin
            // TODO Your code here 
            CacheIndex index = getIndex(curReq.addr);
            Line line = fromMaybe(?, mainMem.data);
            WordOffset offset = getWordOffset(curReq.addr);
            CacheStatus status = Clean;
            Bit#(1) way = lru[index];
            // $display("req in fill, %h, %h", curReq.addr, line[offset]);
            if (isStore(curReq.op)) begin
                Word newWord = getStoreData(line[offset], curReq.data, getByteOffset(curReq.addr), curReq.op);
                line[offset] = newWord;
                status = Dirty;
            end 
            dataArrays[way].req = Valid(DataReq{addr: index, data: line, write: True});
            statusArrays[way].req = Valid(StatusReq{addr: index, data: status, write: True});
            tagArrays[way].req = Valid(TagReq{addr: index, write: True, data: getTag(curReq.addr)});
            lru[index] <= 1 - way;
            state <= Ready;
        end
            
    endrule

    method Maybe#(Word) data;
        // This method should return a Valid output in only two cases:
        // 1. On a load hit (we're in the Lookup state, there's a hit, and
        //    isLoad(curReq.op)).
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

        // This function should take about 5-20 lines of code to implement.
        // TODO Your code here
	    Maybe#(Word) result = Invalid;
        WordOffset offset = getWordOffset(curReq.addr);
        Bit#(1) way = (fromMaybe(?, statusArrays[0].data) != NotValid) && (fromMaybe(?, tagArrays[0].data) == getTag(curReq.addr))? 0 : 1;
                
        if (isHit() && isLoad(curReq.op)) begin
            Line line = fromMaybe(?, dataArrays[way].data);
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
