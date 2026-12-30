// memstress.c -- D-cache data-integrity stress for the Rick-III SoC.
//
// The kernel exercises these continuously; dhrystone and the arch cache
// tests do not (they touch a handful of lines):
//   * write-allocate store misses over a working set >> the 8 KB D-cache
//   * dirty-victim write-back on every eviction (deferred WB queue)
//   * read-modify-write of cache-resident lines and of just-refilled lines
//   * unaligned swl/swr stores, lwl/lwr loads, byte/half streaming
//   * CACHE 0x01 / 0x15 sweeps interleaved with streaming stores
//   * random store/load streams (the kernel's access shape), checked
//     against a shadow copy in uncached memory
//
// Every phase is verified either through an uncached KSEG1 alias (so a lost
// or misaddressed write-back cannot hide in the cache) or against a shadow
// array written through an uncached alias.  A failure prints the phase, the
// index and the expected/got halves (the small printf only knows %s/%d/%x)
// and then writes FAIL to the magic address.

#include <stdint.h>
#include "uart.h"

extern int printf(const char *, ...);

#define KSEG0(pa) ((unsigned long)(0x80000000UL | (pa)))
#define KSEG1(pa) ((unsigned long)(0xA0000000UL | (pa)))

#define REGION_PA   0x01000000UL        /* 16 MB data window */
#define SHADOW_PA   0x02000000UL        /* 32 MB shadow copy (uncached) */
#define WORDS       (64UL * 1024)       /* 512 KB of 64-bit words */
#define USTRIDES    (16UL * 1024)       /* unaligned phase: 128 KB window */
#define BYTES       (32UL * 1024)       /* byte phase: 32 KB */
#define HALVES      (8UL * 1024)        /* half phase: 16 KB */
#define CONFLICT_N  256UL               /* one address per D$ set */
#define CONFLICT_R  32UL
#define RAND_N      (64UL * 1024)       /* random store/load streams */
#define W1_PA       REGION_PA
#define W2_PA       (REGION_PA + 0x2000UL)  /* P11: cold, same sets as W1 */
#define WD_PA       (REGION_PA + 0x4000UL)  /* P11: dirty victim source */
/* One P11 window is 8 KB = 256 lines = all 256 D\$ sets exactly once, so
 * it must be filled with 1024 doublewords (32 B/line = 4 doublewords).
 * The earlier 256*8 = 16 KB loops made W1/W2/WD overlap (they are only
 * 8 KB apart), so each phase clobbered the window it was about to verify. */
#define P11_DW      (256UL * 4)

static inline volatile unsigned int *W32(unsigned long pa) {
    return (volatile unsigned int *)KSEG0(pa);
}
static inline volatile unsigned long long *W64(unsigned long pa) {
    return (volatile unsigned long long *)KSEG0(pa);
}
static inline unsigned char U8(unsigned long pa) {
    return *(volatile unsigned char *)KSEG1(pa);
}
static inline unsigned short U16(unsigned long pa) {
    return *(volatile unsigned short *)KSEG1(pa);
}
static inline unsigned int U32(unsigned long pa) {
    return *(volatile unsigned int *)KSEG1(pa);
}
static inline unsigned long long U64(unsigned long pa) {
    return *(volatile unsigned long long *)KSEG1(pa);
}
static inline void US32(unsigned long pa, unsigned int v) {
    *(volatile unsigned int *)KSEG1(pa) = v;
}

// Unaligned accesses go through packed volatile structs so the compiler emits
// the architecturally correct swl/swr (and lwl/lwr) pair for this endianness
// instead of a hand-written pair with the wrong byte order.
struct __attribute__((packed)) u32p {
    unsigned int v;
};
// Both take a PHYSICAL address and add the cached kseg0 alias, like the
// W32/W64 helpers do.
static inline void st32u(unsigned long pa, unsigned int v) {
    ((volatile struct u32p *)(KSEG0(pa)))->v = v;
}
static inline unsigned int ld32u(unsigned long pa) {
    return ((volatile struct u32p *)(KSEG0(pa)))->v;
}

static uint64_t cpat(unsigned long i) {
    return 0x9E3779B97F4A7C15ULL * (uint64_t)(i + 1) ^ 0xA5A5A5A5A5A5A5A5ULL;
}
static uint32_t bpat(unsigned long i) {
    return 0x9E3779B9U * (uint32_t)(i + 1) ^ 0x5A5A5A5AU;
}

static void fail(const char *phase, unsigned long idx, uint64_t exp, uint64_t got) {
    printf("MEMSTRESS FAIL phase=%s idx=%x exp=%x:%x got=%x:%x\n", phase,
           (unsigned int)idx, (unsigned int)(exp >> 32), (unsigned int)exp,
           (unsigned int)(got >> 32), (unsigned int)got);
    uart_flush();
    *(volatile unsigned long *)0xB0000000UL = 0UL;
    for (;;) {
    }
}

static inline void cacheop_wb_inv(unsigned long va) {
    __asm__ __volatile__("cache 1, 0(%0)" ::"r"(va) : "memory");
}
static inline void cacheop_hit_wb_inv(unsigned long va) {
    __asm__ __volatile__("cache 0x15, 0(%0)" ::"r"(va) : "memory");
}

// Index Writeback-Invalidate D over one 8 KB index window: 256 sets x 32 B
// covers every line of the direct-mapped 8 KB D-cache.
static void dcache_flush_all(void) {
    unsigned long a;
    for (a = 0; a < 8192; a += 32) cacheop_wb_inv(KSEG0(REGION_PA) + a);
}

int main(void) {
    uart_init(27);
    printf("MEMSTRESS start pa=%x words=%d\n", (unsigned int)REGION_PA,
           (int)WORDS);
    uart_flush();

    // ---------------- P1: cold streaming store misses ----------------
    // 512 KB of 8-byte stores: 16384 lines, so all but the last 256 lines are
    // evicted as we go and the tail stays dirty in the cache.
    printf("P1 cached stream\n");
    {
        volatile unsigned long long *c = W64(REGION_PA);
        unsigned long i;
        for (i = 0; i < WORDS; i++) c[i] = cpat(i);
    }
    dcache_flush_all();

    // ---------------- P2: verify P1 uncached ----------------
    printf("P2 verify\n");
    {
        unsigned long i;
        for (i = 0; i < WORDS; i++) {
            uint64_t got = U64(REGION_PA + i * 8), exp = cpat(i);
            if (got != exp) fail("P1", i, exp, got);
        }
    }

    // ---------------- P3: dirty victim write-back ----------------
    // Same window with a different pattern: every store misses a CLEAN line,
    // installs a DIRTY one, and the next miss evicts a dirty line, so nearly
    // every store drives one write-back through the WB queue.  A hit-WB-inval
    // and a flush sweep are interleaved while the queue drains.
    printf("P3 dirty stream\n");
    {
        volatile unsigned long long *c = W64(REGION_PA);
        unsigned long i;
        for (i = 0; i < WORDS; i++) c[i] = ~cpat(i);
        for (i = 0; i < 1024; i++) c[i] = cpat(i) ^ 0xFFFFULL;
        cacheop_hit_wb_inv(KSEG0(REGION_PA));
        for (i = 1024; i < 2048; i++) c[i] = cpat(i) ^ 0xFFFFULL;
    }
    dcache_flush_all();

    // ---------------- P4: verify P3 uncached ----------------
    printf("P4 verify\n");
    {
        unsigned long i;
        for (i = 0; i < WORDS; i++) {
            uint64_t exp = (i < 2048) ? (cpat(i) ^ 0xFFFFULL) : ~cpat(i);
            uint64_t got = U64(REGION_PA + i * 8);
            if (got != exp) fail("P3", i, exp, got);
        }
    }

    // ---------------- P5: unaligned swl/swr + lwl/lwr ----------------
    // 32-bit pattern at base + i*8 + 1: every store straddles two 32-bit
    // halves of a line and needs the merge path; the lines are then evicted
    // dirty.  Read back with the unaligned load pair (cached) and byte-wise
    // through the uncached alias (ground truth).
    printf("P5 unaligned\n");
    {
        unsigned long i;
        for (i = 0; i < USTRIDES; i++)
            st32u(REGION_PA + i * 8 + 1, bpat(i));
        for (i = 0; i < USTRIDES; i++) {
            unsigned int exp = bpat(i);
            unsigned int got = ld32u(REGION_PA + i * 8 + 1);
            if (got != exp) fail("P5l", i, exp, got);
        }
        dcache_flush_all();
        for (i = 0; i < USTRIDES; i++) {
            unsigned int exp = bpat(i);
            unsigned long a = REGION_PA + i * 8 + 1;
            unsigned int k;
            for (k = 0; k < 4; k++) {
                unsigned int got = U8(a + k);
                unsigned int e = (exp >> (8 * k)) & 0xFF;
                if (got != e) fail("P5b", (i << 8) | k, e, got);
            }
        }
    }

    // ---------------- P6: byte / half streaming ----------------
    printf("P6 bytes\n");
    {
        volatile unsigned char *cb = (volatile unsigned char *)KSEG0(REGION_PA);
        volatile unsigned short *ch = (volatile unsigned short *)KSEG0(REGION_PA + BYTES);
        unsigned long i;
        for (i = 0; i < BYTES; i++) cb[i] = (unsigned char)bpat(i);
        for (i = 0; i < HALVES; i++) ch[i] = (unsigned short)bpat(i);
        // Cached read-back first (hits / refills of lines just merged).
        for (i = 0; i < BYTES; i++) {
            unsigned int got = cb[i], exp = (unsigned char)bpat(i);
            if (got != exp) fail("P6c", i, exp, got);
        }
        for (i = 0; i < HALVES; i++) {
            unsigned int got = ch[i], exp = (unsigned short)bpat(i);
            if (got != exp) fail("P6h", i, exp, got);
        }
        dcache_flush_all();
        for (i = 0; i < BYTES; i++) {
            unsigned int got = U8(REGION_PA + i), exp = (unsigned char)bpat(i);
            if (got != exp) fail("P6b", i, exp, got);
        }
        for (i = 0; i < HALVES; i++) {
            unsigned int got = U16(REGION_PA + BYTES + i * 2);
            unsigned int exp = (unsigned short)bpat(i);
            if (got != exp) fail("P6u", i, exp, got);
        }
    }

    // ---------------- P7: same-set conflict thrash ----------------
    // Every address maps to the same D$ set (8 KB stride), so each store
    // evicts the previous line while it is still dirty.
    printf("P7 conflict\n");
    {
        unsigned long r, k;
        for (r = 0; r < CONFLICT_R; r++)
            for (k = 0; k < CONFLICT_N; k++)
                *W32(REGION_PA + k * 8192) = bpat(r * CONFLICT_N + k) ^ (uint32_t)r;
        dcache_flush_all();
        for (k = 0; k < CONFLICT_N; k++) {
            uint32_t exp = bpat((CONFLICT_R - 1) * CONFLICT_N + k) ^ (uint32_t)(CONFLICT_R - 1);
            uint32_t got = U32(REGION_PA + k * 8192);
            if (got != exp) fail("P7", k, exp, got);
        }
    }

    // ---------------- P8: read-modify-write, resident and spilling ------
    // A 4 KB window is fully cache-resident (hits only); a 16 KB window
    // spills, so each pass mixes hits and dirty evictions.  Clean lines are
    // resident here, so after a flush the memory image must equal the
    // recomputed pattern.
    printf("P8 rmw\n");
    {
        unsigned long i, r;
        for (i = 0; i < 1024; i++) *W32(REGION_PA + i * 4) = bpat(i) ^ 0x11111111U;
        for (r = 0; r < 7; r++)
            for (i = 0; i < 1024; i++)
                *W32(REGION_PA + i * 4) ^= 0x01010101U;
        for (i = 0; i < 1024; i++) {
            uint32_t exp = bpat(i) ^ 0x11111111U ^ 0x01010101U;
            uint32_t got = *W32(REGION_PA + i * 4);
            if (got != exp) fail("P8c", i, exp, got);
        }
        for (i = 0; i < 4096; i++) *W32(REGION_PA + i * 4) = bpat(i) ^ 0x22222222U;
        for (r = 0; r < 5; r++)
            for (i = 0; i < 4096; i++)
                *W32(REGION_PA + i * 4) ^= 0x04040404U;
        dcache_flush_all();
        for (i = 0; i < 4096; i++) {
            uint32_t exp = bpat(i) ^ 0x22222222U ^ 0x04040404U;
            uint32_t got = U32(REGION_PA + i * 4);
            if (got != exp) fail("P8s", i, exp, got);
        }
    }

    // ---------------- P9: random store stream vs uncached shadow -------
    // The kernel's access shape: random addresses over a working set far
    // larger than the cache, each store immediately shadowed through the
    // uncached alias.  Region and shadow are first pre-filled with the same
    // image so that words the random stream never touches still compare
    // equal; only the value of the LAST store to each word matters.
    printf("P9 random store\n");
    {
        uint32_t s = 0x12345678U;
        unsigned long i;
        for (i = 0; i < WORDS; i++) *(volatile unsigned long long *)KSEG0(REGION_PA + i * 8) = 0ULL;
        dcache_flush_all();
        for (i = 0; i < WORDS; i++) *(volatile unsigned long long *)KSEG1(SHADOW_PA + i * 8) = 0ULL;
        for (i = 0; i < RAND_N; i++) {
            uint32_t idx;
            s = s * 1103515245U + 12345U;
            idx = (s >> 7) & (unsigned)(WORDS * 2 - 1); /* 32-bit words */
            s = s * 1103515245U + 12345U;
            *W32(REGION_PA + idx * 4) = s;
            US32(SHADOW_PA + idx * 4, s);
        }
        dcache_flush_all();
        for (i = 0; i < WORDS; i++) {
            uint64_t got = *(volatile unsigned long long *)KSEG1(REGION_PA + i * 8);
            uint64_t exp = *(volatile unsigned long long *)KSEG1(SHADOW_PA + i * 8);
            if (got != exp) fail("P9", i * 2, exp, got);
        }
    }

    // ---------------- P10: random load stream, cached vs uncached ------
    // Memory is clean after P9, so a cached load and an uncached load of the
    // same word must agree; a mismatch is a bad refill or a stale line.
    printf("P10 random load\n");
    {
        uint32_t s = 0x9E3779B9U;
        unsigned long i;
        for (i = 0; i < RAND_N; i++) {
            uint32_t idx, a, b;
            s = s * 1103515245U + 12345U;
            idx = (s >> 7) & (unsigned)(WORDS * 2 - 1);
            a = *W32(REGION_PA + idx * 4);
            b = U32(REGION_PA + idx * 4);
            if (a != b) fail("P10", idx, b, a);
        }
    }

    // ---------------- P11: dirty-victim eviction address + cold cacheop ----
    // Phase A fills one full 8 KB window (all 256 sets) with dirty lines,
    // phase B fills the SAME sets with a second window, forcing 256 dirty
    // victim write-backs, and phase C issues hit-type cacheops on a THIRD,
    // cold window that shares the indices but not the tags.  Every window is
    // verified through the uncached alias, so a write-back that lands at the
    // wrong physical address (or a hit-type cacheop that ignores the tag)
    // shows up as a destroyed line in W2 or WD.
    printf("P11 victim+cacheop\n");
    {
        unsigned long i;
        const uint64_t MARK = 0xDEADBEEFCAFEF00DULL;
        dcache_flush_all();                          /* whole D$ clean */
        for (i = 0; i < P11_DW; i++)              /* WD: dirty, all sets */
            *(volatile unsigned long long *)W64(WD_PA + i * 8) = cpat(i) ^ 0x5A5A5A5A5A5A5A5AULL;
        for (i = 0; i < P11_DW; i++)              /* W2: uncached marker */
            *(volatile unsigned long long *)KSEG1(W2_PA + i * 8) = MARK;
        for (i = 0; i < P11_DW; i++) {            /* checkpoint 0 */
            uint64_t got = *(volatile unsigned long long *)KSEG1(W2_PA + i * 8);
            if (got != MARK) fail("P11-0", i * 8, MARK, got);
        }
        for (i = 0; i < P11_DW; i++)              /* W1: evicts WD */
            *(volatile unsigned long long *)W64(W1_PA + i * 8) = cpat(i);
        for (i = 0; i < P11_DW; i++) {            /* checkpoint 1 */
            uint64_t got = *(volatile unsigned long long *)KSEG1(W2_PA + i * 8);
            if (got != MARK) fail("P11-1", i * 8, MARK, got);
        }
        for (i = 0; i < 256; i++)                    /* cold, tag mismatch */
            cacheop_hit_wb_inv(KSEG0(W2_PA + i * 32));
        for (i = 0; i < P11_DW; i++) {            /* checkpoint 2 */
            uint64_t got = *(volatile unsigned long long *)KSEG1(W2_PA + i * 8);
            if (got != MARK) fail("P11-2", i * 8, MARK, got);
        }
        dcache_flush_all();
        for (i = 0; i < P11_DW; i++) {
            uint64_t exp = cpat(i);
            uint64_t got = *(volatile unsigned long long *)KSEG1(W1_PA + i * 8);
            if (got != exp) fail("P11a", i * 8, exp, got);
        }
        for (i = 0; i < P11_DW; i++) {
            uint64_t exp = cpat(i) ^ 0x5A5A5A5A5A5A5A5AULL;
            uint64_t got = *(volatile unsigned long long *)KSEG1(WD_PA + i * 8);
            if (got != exp) fail("P11d", i * 8, exp, got);
        }
    }

    printf("MEMSTRESS PASS\n");
    uart_flush();
    *(volatile unsigned long *)0xB0000000UL = 1UL;
    for (;;) {
    }
}
