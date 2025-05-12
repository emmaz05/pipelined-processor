
// #include "model.h"
// #include "weights.h"
// #include "utils.h"
// #include "mul.h"


// #define OUTPUT_MAX 127
// #define OUTPUT_MIN -128

// int32_t requantize_single_rounding(const int32_t val, const int32_t multiplier, const int32_t shift) {
//     const int32_t total_shift = 31 - shift;
//     const int64_t new_val = val * (int64_t)multiplier;

//     int32_t result = new_val >> (total_shift - 1);
//     result = (result + 1) >> 1;

//     return result;
// }

// void fully_connected(const int8_t* input, const int32_t input_ch, const int8_t* filter, int8_t* output,
//                      const int32_t output_ch, const int32_t input_offset, const int32_t output_offset,
//                      const int32_t multiplier, const int32_t shift) {
    
//     // for (int oc = 0; oc < output_ch; oc++) {
//     //     int accumulator = 0;
//     //     for (int ic = 0; ic < input_ch; ic++) {
//     //         accumulator += ((int32_t)input[ic] + input_offset) * (int32_t)filter[oc * input_ch + ic];
//     //     }
//     //     // per-tensor quantization
//     //     accumulator = requantize_single_rounding(accumulator, multiplier, shift);
//     //     accumulator += output_offset;
//     //     accumulator = accumulator > OUTPUT_MAX ? OUTPUT_MAX : accumulator;
//     //     accumulator = accumulator < OUTPUT_MIN ? OUTPUT_MIN : accumulator;
//     //     output[oc] = (int8_t)(accumulator);
//     // }
//     uint32_t ADD128 = 0x80808080u;
//     int32_t  words  = (input_ch + 3) >> 2; // number of words needed

//     uint32_t packed_input[words];
//     for (int w = 0; w < words; ++w) {
//         packed_input[w] = (*(const uint32_t*)(input + (w << 2))) ^ ADD128;
//     }

//     // process output neurons in groups of 4 
//     int oc = 0;
//     for (; oc + 3 < output_ch; oc += 4) {
//         int32_t acc0 = 0, acc1 = 0, acc2 = 0, acc3 = 0;

//         // pointers to the rows of the weights
//         const int8_t* fptr0 = filter + oc * input_ch;
//         const int8_t* fptr1 = fptr0 + input_ch;
//         const int8_t* fptr2 = fptr1 + input_ch;
//         const int8_t* fptr3 = fptr2 + input_ch;

//         // inner product
//         #pragma GCC unroll 20
//         for (int w = 0; w < words; ++w) {
//             uint32_t w0 = *(const uint32_t*)(fptr0 + (w << 2));
//             uint32_t w1 = *(const uint32_t*)(fptr1 + (w << 2));
//             uint32_t w2 = *(const uint32_t*)(fptr2 + (w << 2));
//             uint32_t w3 = *(const uint32_t*)(fptr3 + (w << 2));

//             uint32_t in = packed_input[w];

//             acc0 += packmul(in, w0);
//             acc1 += packmul(in, w1);
//             acc2 += packmul(in, w2);
//             acc3 += packmul(in, w3);
//         }

//         // tail channels 
//         for (int ic = words << 2; ic < input_ch; ++ic) {
//             int32_t x = (int32_t)input[ic] + input_offset;
//             acc0 += x * filter[(oc + 0) * input_ch + ic];
//             acc1 += x * filter[(oc + 1) * input_ch + ic];
//             acc2 += x * filter[(oc + 2) * input_ch + ic];
//             acc3 += x * filter[(oc + 3) * input_ch + ic];
//         }

//         int32_t* accs[4] = { &acc0, &acc1, &acc2, &acc3 };
//         #pragma GCC unroll 20
//         for (int i = 0; i < 4; ++i) {
//             int32_t a = requantize_single_rounding(*accs[i], multiplier, shift) + output_offset;
//             if (a > OUTPUT_MAX) a = OUTPUT_MAX;
//             if (a < OUTPUT_MIN) a = OUTPUT_MIN;
//             output[oc + i] = (int8_t) a;
//         }
//     }

//     // leftover outputs
//     for (; oc < output_ch; ++oc) {
//         int32_t acc = 0;
//         const int8_t* fptr = filter + oc * input_ch;
        
//         for (int w = 0; w < words; ++w) {
//             acc += packmul(packed_input[w], *(const uint32_t*)(fptr + (w << 2)));
//         }

//         #pragma GCC unroll 20
//         for (int ic = words << 2; ic < input_ch; ++ic) {
//             acc += ((int32_t)input[ic] + input_offset) * fptr[ic];
//         }
//         acc  = requantize_single_rounding(acc, multiplier, shift) + output_offset;
//         if (acc >  OUTPUT_MAX) acc =  OUTPUT_MAX;
//         if (acc <  OUTPUT_MIN) acc =  OUTPUT_MIN;
//         output[oc] = (int8_t) acc;
//     }
// }

// static int8_t buffer[1100];

// int8_t* getInput() { return &buffer[0]; }
// int8_t* getOutput() { return &buffer[100]; }

// void inference() {
//     fully_connected(&buffer[0], 784, weight0, &buffer[784], 300, 128, -128, 1714425232, -10);
//     fully_connected(&buffer[784], 300, weight1, &buffer[0], 100, 128, -128, 1490186346, -8);
//     fully_connected(&buffer[0], 100, weight2, &buffer[100], 10, 128, 21, 1349101615, -9);
// }

// void wrong_inference() {
//     // only perform 2 last layer (for finishing the simulation in time)
//     for(int i = 0; i < 300; i++) {
//         buffer[i + 784] = buffer[i];
//     }
//     fully_connected(&buffer[784], 300, weight1, &buffer[0], 100, 128, -128, 1490186346, -8);
//     fully_connected(&buffer[0], 100, weight2, &buffer[100], 10, 128, 21, 1349101615, -9);
// }


#include "model.h"
#include "weights.h"
#include "utils.h"
#include "mul.h"

#pragma GCC optimize ("O3")


#define OUTPUT_MAX 127
#define OUTPUT_MIN -128

static inline int32_t requantize_single_rounding(const int32_t val, const int32_t multiplier, const int32_t shift) {
    int32_t v_upper =  val >> 16;         // sign extended upper half
    int32_t v_lower =  val & 0xFFFF;      // zero extended lower half
    int32_t m_upper =  multiplier >> 16;
    int32_t m_lower =  multiplier & 0xFFFF;

    int32_t upper = (v_upper * m_upper) + ((v_upper * m_lower + v_lower * m_upper) >> 16);

    int32_t result = upper >> (30 - shift);
    return (result + 1) >> 1;
}

static inline void fully_connected(const int8_t* input, const int32_t input_ch, const int8_t* filter, int8_t* output,
                     const int32_t output_ch, const int32_t input_offset, const int32_t output_offset,
                     const int32_t multiplier, const int32_t shift) {

    // for (int oc = 0; oc < output_ch; oc++) {
    //     int accumulator = 0;
    //     for (int ic = 0; ic < input_ch; ic++) {
    //         accumulator += ((int32_t)input[ic] + input_offset) * (int32_t)filter[oc * input_ch + ic];
    //     }
    //     // per-tensor quantization
    //     accumulator = requantize_single_rounding(accumulator, multiplier, shift);
    //     accumulator += output_offset;
    //     accumulator = accumulator > OUTPUT_MAX ? OUTPUT_MAX : accumulator;
    //     accumulator = accumulator < OUTPUT_MIN ? OUTPUT_MIN : accumulator;
    //     output[oc] = (int8_t)(accumulator);
    // }
    uint32_t* vals = (uint32_t *)input;
    uint32_t* weights = (uint32_t *)filter;

    for (int i = 0; i < input_ch/4; i ++){
        vals[i] = vals[i] ^ 0x80808080;
    }
    
   
    for (int oc = 0; oc < output_ch; oc++) {
        int accumulator = 0;

        #pragma GCC unroll 25
        for (int ic = 0; ic < input_ch/4; ic++) {
            accumulator += packmul(vals[ic], weights[oc *input_ch/4 + ic]);
        }
        // per-tensor quantization
        accumulator = requantize_single_rounding(accumulator, multiplier, shift);
        accumulator += output_offset;
        accumulator = accumulator > OUTPUT_MAX ? OUTPUT_MAX : accumulator;
        accumulator = accumulator < OUTPUT_MIN ? OUTPUT_MIN : accumulator;
        output[oc] = (int8_t)(accumulator);
    }
}


static int8_t buffer[1100];

int8_t* getInput() { return &buffer[0]; }
int8_t* getOutput() { return &buffer[100]; }

void inference() {
    fully_connected(&buffer[0], 784, weight0, &buffer[784], 300, 128, -128, 1714425232, -10);
    fully_connected(&buffer[784], 300, weight1, &buffer[0], 100, 128, -128, 1490186346, -8);
    fully_connected(&buffer[0], 100, weight2, &buffer[100], 10, 128, 21, 1349101615, -9);
}

void wrong_inference() {
    // only perform 2 last layer (for finishing the simulation in time)
    for(int i = 0; i < 300; i++) {
        buffer[i + 784] = buffer[i];
    }
    fully_connected(&buffer[784], 300, weight1, &buffer[0], 100, 128, -128, 1490186346, -8);
    fully_connected(&buffer[0], 100, weight2, &buffer[100], 10, 128, 21, 1349101615, -9);
}

