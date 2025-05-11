// Don't change signature of existing functions. You may write additional helper functions if you want.


// Description: 32-bit right barrel shifter
// Arguments: in (value to be shifted); sftSz (shift size); sft_in (the bit shifted in)
// Return: {sft_in's, in[31:sftSz]}
function Bit#(32) barrelRShift(Bit#(32) in, Bit#(5) sftSz, Bit#(1) sft_in);
    Bit#(32) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    Bit#(16) new_sft_16 = signExtend(sft_in);
    Bit#(8) new_sft_8 = signExtend(sft_in);
    Bit#(4) new_sft_4 = signExtend(sft_in);
    Bit#(2) new_sft_2 = signExtend(sft_in);
    in = (sftSz[4] == 1)? {new_sft_16, in[31:16]}: in;
    in = (sftSz[3] == 1)? {new_sft_8, in[31:8]}: in;
    in = (sftSz[2] == 1)? {new_sft_4, in[31:4]}: in;
    in = (sftSz[1] == 1)? {new_sft_2, in[31:2]}: in;
    in = (sftSz[0] == 1)? {sft_in, in[31:1]}: in;
    
    return in;
endfunction

// Description: 32-bit arithmetic/logic right shifter
// Arguments: in (value to be shifted); sftSz (shift size); arith (1 = arithmetic, 0 = logic)
// Return: in >> sftSz
function Bit#(32) sr32(Bit#(32) in, Bit#(5) sftSz, Bit#(1) arith);
    Bit#(32) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    Bit#(1) msb = in[31];
    Bit#(1) sft_in = (arith == 1)? msb : 0;
    ret = barrelRShift(in, sftSz, sft_in);
    return ret;
endfunction


// Description: 32-bit logic left shifter
// Arguments: in (values to be shifted); sftSz (shift size)
// Return: a << b
function Bit#(32) sll32(Bit#(32) in, Bit#(5) sftSz);
    Bit#(32) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    in = reverseBits(in);
    ret = barrelRShift(in, sftSz, 0);
    ret = reverseBits(ret);
    return ret;
endfunction


// Description: 32-bit FULL shifter
// Arguments: in (value to be shifted); sftSz (shift size);
// ShiftTypes:
// LogicalRightShift
// ArithmeticRightShift
// LeftShift
//
// Return: in >> sftSz when right shift; in << sftSz otherwise
typedef enum {LogicalRightShift, ArithmeticRightShift, LeftShift} ShiftType;

function Bit#(32) sft32(Bit#(32) in, Bit#(5) sftSz, ShiftType shiftType);
    Bit#(32) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////

    in = (shiftType == LeftShift)? reverseBits(in) : in;
    Bit#(1) sft_in = (shiftType == ArithmeticRightShift)? in[31] : 0;
    ret = barrelRShift(in, sftSz, sft_in);
    ret = (shiftType == LeftShift)? reverseBits(ret) : ret;

    return ret;
endfunction



// Description: one-bit less-than comparator
// Arguments: a, b (1-bit values), eq, lt (eq and lt from previous comparator)
// Return: {eq_i, lt_i}
function Bit#(2) cmp(Bit#(1) a, Bit#(1) b, Bit#(1) eq, Bit#(1) lt);
    Bit#(2) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    Bit#(1) new_eq = ~(a ^ b) & eq;  
    Bit#(1) new_lt = lt | (eq & ~a & b);    
    ret = {new_eq, new_lt};
    return ret;
endfunction

// Description: unsigned 32-bit less-than comparator
// Arguments: a, b unsigned 32-bit values
// Return: 1 if a < b
function Bit#(1) ltu32(Bit#(32) a, Bit#(32) b);
    Bit#(1) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    Bit#(1) eq = 1;
    Bit#(1) lt = 0;
    for (Integer i = 31; i > -1; i = i - 1) begin
        Bit#(2) hi = cmp(a[i], b[i], eq, lt);
        eq = hi[1];
        lt = hi[0];
    end
    return lt;
endfunction

// Description: Signed/Unsigned 32-bit less-than comparator
// Arguments: a b (32-bit values); isSigned (signed comparator when 1, unsigned otherwise)
// Return: 1 if a < b
function Bit#(1) lt32(Bit#(32) a, Bit#(32) b, Bit#(1) isSigned);
    Bit#(1) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    Bit#(32) new_a = (isSigned == 1)? {(~a[31]), a[30:0]} : a;
    Bit#(32) new_b = (isSigned == 1)? {(~b[31]), b[30:0]} : b;
    ret = ltu32(new_a, new_b);
    return ret;
endfunction

// Description: one-bit full adder
// Arguments: a, b, carry in
// Return: {carry out, sum}
function Bit#(2) fullAdder(Bit#(1) a, Bit#(1) b, Bit#(1) carryIn);
    Bit#(2) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    Bit#(1) carryOut = (a & b) | (a & carryIn) | (b & carryIn);
    Bit#(1) sum = a ^ b ^ carryIn;
    ret = {carryOut, sum};
    return ret;
endfunction

// Description: n-bit ripple-carry adder with a carry-in
// Arguments: a, b, carryIn
// Return: sum of a, b, and carryIn
function Bit#(n) rca#(Integer n)(Bit#(n) a, Bit#(n) b, Bit#(1) carryIn);
    Bit#(n) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    for (Integer i = 0; i < n; i = i + 1) begin
        Bit#(2) temp = fullAdder(a[i], b[i], carryIn);
        ret[i] = temp[0];
        carryIn = temp[1];
    end
    return ret;
endfunction

// Description: n-bit ripple-carry adder/subractor
// Arguments: a, b (n-bit operands); isSub (1 => subtract, 0 => add)
// Return: isSub == 0 ? a + b : a - b
function Bit#(n) addSub#(Integer n)(Bit#(n) a, Bit#(n) b, Bit#(1) isSub);
    Bit#(n) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    b = (isSub == 0)? b : ~b;
    Bit#(1) carryIn = (isSub == 0)? 0 : 1;
    ret = fastAdd#(n)(a, b, carryIn);
    return ret;
endfunction

// Alu Functions:
// Add: 32-bit Addition         (a + b)
// Sub: 32-bit Subtraction      (a - b)
// And: 32-bit Bitwise And      (a & b)
// Or: 32-bit Bitwise Or        (a | b)
// Xor: 32-bit Bitwise Xor      (a ^ b)
// Slt: Set less than           (a <u b ? 1 : 0)
// Sltu: Set less than unsigned (a <s b ? 1:0)
// Sll: Left logic shfit        (a << b)
// Srl: Right logic shift       (a >>u b)
// Sra: Right arithmetic shift  (a >>s b)
typedef enum {Add, Sub, And, Or, Xor, Slt, Sltu, Sll, Srl, Sra, PackMul, Mul} AluFunc;

// Description: Arithmetic Logic Unit (ALU)
// Arguments: a, operand a; b, operand b; func, ALU operation
// Return: output of ALU
function Bit#(32) alu(Bit#(32) a, Bit#(32) b, AluFunc func);
    Bit #(32) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    if (func == Add || func == Sub) begin
        Bit #(1) isSub = (func == Add)? 0 : 1;
        ret = addSub#(32)(a, b, isSub);
    end else if (func == And) begin
        ret = a & b;
    end else if (func == Or) begin
        ret = a | b;
    end else if (func == Xor) begin
        ret = a ^ b;
    end else if (func == Slt || func == Sltu) begin
        Bit #(1) isSigned = (func == Slt)? 1 : 0;
        ret = zeroExtend(lt32(a, b, isSigned));
    end else if (func == PackMul) begin
        Bit#(16) su0 = zeroExtend(a[ 7: 0]) ;
        Bit#(16) su1 = zeroExtend(a[15: 8]) ;
        Bit#(16) su2 = zeroExtend(a[23:16]) ;
        Bit#(16) su3 = zeroExtend(a[31:24]) ;

        Bit#(16) sy0 = signExtend(b[ 7: 0]) ;
        Bit#(16) sy1 = signExtend(b[15: 8]) ;
        Bit#(16) sy2 = signExtend(b[23:16]) ;
        Bit#(16) sy3 = signExtend(b[31:24]) ;

        Bit#(32) sum = fastAdd#(32)(signExtend(fastAdd#(32)(signExtend(su0 * sy0), signExtend(su1 * sy1), 0)), signExtend(fastAdd#(32)(signExtend(su2 * sy2), signExtend(su3 * sy3), 0)), 0);
        ret = sum;
    end else begin
        ShiftType sft_type = (func == Sll)? LeftShift : LogicalRightShift;
        sft_type = (func == Sra)? ArithmeticRightShift : sft_type;
        ret = sft32(a, b[4:0], sft_type);
    end 
    return ret;
endfunction


// Description: Alternative shifter implementation (Discussion Question)
function Bit#(32) sft32_alt(Bit#(32) in, Bit#(5) sftSz, ShiftType shiftType);
    return (shiftType == LeftShift) ? sft32(in, sftSz, LeftShift) : ((shiftType == ArithmeticRightShift)? sft32(in, sftSz, ArithmeticRightShift) : sft32(in, sftSz, LogicalRightShift));
endfunction


// Description: N-bit fast adder with a carry-in (Design Exercise)
// Arguments: a, b, carryIn
// Return: sum of a, b, and carryIn
function Bit#(n) fastAdd#(Integer n)(Bit#(n) a, Bit#(n) b, Bit#(1) carryIn);
    Bit#(n) ret = 0;
    //////////////////
    // YOUR CODE HERE
    /////////////////
    ret = fastAddHelper#(n)(a, b, carryIn)[n - 1 : 0];
    return ret;
endfunction

function Bit#(n + 1) fastAddHelper#(Integer n)(Bit#(n) a, Bit#(n) b, Bit#(1) carryIn);
    Bit#(n + 1) ret = 0;
    if (n == 1) begin
        ret = fullAdder(a, b, carryIn);
    end else begin
        Bit#(n/2 + 1) lower = fastAddHelper#(n/2)(a[n/2 - 1 : 0], b[n/2 - 1 : 0], carryIn);
        Bit#(n/2 + 1) higher_0 = fastAddHelper#(n/2)(a[n - 1 : n/2], b[n - 1 : n/2], 0);
        Bit#(n/2 + 1) higher_1 = fastAddHelper#(n/2)(a[n - 1 : n/2], b[n - 1 : n/2], 1);
        Bit#(1) carryOut = lower[n/2];
        Bit#(n/2 + 1) higher = (carryOut == 1)? higher_1 : higher_0;
        ret = {higher, lower[n/2 - 1: 0]};
    end
    return ret;
endfunction
