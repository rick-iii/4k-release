// dhrystone.c — Dhrystone 2.2 benchmark, ported to the Rick-III SoC.
//
// Based on the original "dry.c" (C, Version 2.2) by Reinhold P. Weicker,
// as kept in Keith-S-Thompson/dhrystone (original-sources/dry.c).  The
// benchmark loop (main's for-Run_Index body and Proc_1..8 / Func_1..3)
// is unchanged; only the environment is adapted for bare-metal MIPS III:
//   - timing:  CP0 Count register (reg 9), which increments every SECOND
//              clock (R4400 doc: Count rate = half the pipeline rate), so
//              with the 50 MHz SoC clock the Count tick rate is 25 MHz
//   - memory:  the two records are statically allocated (no malloc)
//   - libc:    local strcpy/strcmp replace <string.h>; both copy/compare
//              8 bytes per iteration with ldl/ldr + sdl/sdr, the way a
//              MIPS libc does (DHRY_NAIVE_STRINGS=1 = byte loops)
//   - output:  the common SoC printf (UART) replaces stdio; the two
//              floating-point results are computed in 64-bit integer math
//              and printed with one decimal place
//   - harness: uart_flush() then the magic-address PASS write so the
//              testbench terminates cleanly after the results print
//
// Run:  make dhrystone ; runSoC dhrystone ...

#include "uart.h"
#include "printf.h"

#define Version "C, Version 2.2"

/* ------------------------------------------------------------------ */
/* Local libc substitutes (freestanding, no <string.h>)               */
/*                                                                    */
/* A MIPS libc (newlib's mips memcpy/strlen, glibc's word-at-a-time    */
/* helpers) moves 8 bytes per iteration using ldl/ldr + sdl/sdr and    */
/* finds the NUL terminator with a SWAR "has a zero byte" test.  The   */
/* original dry.c file used a plain byte loop; on this core that costs */
/* 7 instructions and 11 cycles per character (the destination        */
/* pointer is even spilled to the stack every iteration), which is    */
/* 72% of all Dhrystone cycles.  DHRY_NAIVE_STRINGS=1 restores the     */
/* byte loops to reproduce the byte-at-a-time score in README.md.      */
/* ------------------------------------------------------------------ */
#ifndef DHRY_NAIVE_STRINGS
#define DHRY_NAIVE_STRINGS 0
#endif

#if DHRY_NAIVE_STRINGS

static void my_strcpy(char *d, const char *s)
{
    while ((*d++ = *s++) != '\0')
        ;
}

static int my_strcmp(const char *a, const char *b)
{
    while (*a && (*a == *b)) {
        a++;
        b++;
    }
    return (int)(unsigned char)*a - (int)(unsigned char)*b;
}

#else   /* word-at-a-time */

typedef unsigned long long u64;

/* 0x80 in a byte lane iff that lane is zero (SWAR, no branch per byte) */
#define HAS_ZERO(x) \
    (((x) - 0x0101010101010101ULL) & ~(x) & 0x8080808080808080ULL)

/* Unaligned 8-byte load/store pairs: exactly what a MIPS libc uses, and */
/* what the R4000's own unaligned-access hardware is designed to run.    */
/* The pair's opcode order is endianness-dependent: on little-endian the */
/* R form comes first (LDR/SDR at offset 0, LDL/SDL at 7), on big-endian */
/* the L form does (R4000 UM examples: LDL p. A-86, LDR p. A-89, SDL     */
/* p. A-133, SDR p. A-136).  Using the wrong order silently yields a     */
/* value that is not the doubleword at the address, so the byte-at-a-    */
/* time fallback in my_strcpy/my_strcmp never gets bypassed.             */
#if defined(__MIPSEL__) || defined(__MIPSEL)
#  define ULD8_ASM "ldr %0,0(%1)\n\tldl %0,7(%1)"
#  define UST8_ASM "sdr %0,0(%1)\n\tsdl %0,7(%1)"
#else
#  define ULD8_ASM "ldl %0,0(%1)\n\tldr %0,7(%1)"
#  define UST8_ASM "sdl %0,0(%1)\n\tsdr %0,7(%1)"
#endif

static inline u64 load8u(const void *p)
{
    u64 w;
    __asm__ __volatile__(ULD8_ASM : "=&r"(w) : "r"(p));
    return w;
}

static inline void store8u(void *p, u64 w)
{
    __asm__ __volatile__(UST8_ASM : : "r"(w), "r"(p) : "memory");
}

static void my_strcpy(char *d, const char *s)
{
    /* bulk-copy only words that contain no NUL, then finish the last <8
       bytes byte-at-a-time: storing a word that holds the terminator
       would write past the end of the destination string. */
    for (;;) {
        u64 w = load8u(s);
        if (HAS_ZERO(w))
            break;
        store8u(d, w);
        s += 8;
        d += 8;
    }
    while ((*d++ = *s++) != '\0')
        ;
}

static int my_strcmp(const char *a, const char *b)
{
    /* equal words without a NUL in either mean 8 equal characters */
    for (;;) {
        u64 wa = load8u(a);
        u64 wb = load8u(b);
        if (HAS_ZERO(wa) || HAS_ZERO(wb) || wa != wb)
            break;
        a += 8;
        b += 8;
    }
    while (*a && (*a == *b)) {
        a++;
        b++;
    }
    return (int)(unsigned char)*a - (int)(unsigned char)*b;
}

#endif  /* DHRY_NAIVE_STRINGS */

/* ------------------------------------------------------------------ */
/* Timing: CP0 Count register (reg 9).  R4400 UM (Ed. 2, "Count Register   */
/* (9)"): the Count register "increment[s] at a constant rate -- half the  */
/* pipeline rate" — i.e. once per SECOND clock (the core's PC superpipe).  */
/* ------------------------------------------------------------------ */
#define HZ (25000000UL)        /* Count tick rate: 50 MHz SoC clock / 2 */

static unsigned long read_count(void)
{
    unsigned long v;
    __asm__ __volatile__("mfc0 %0, $9" : "=r"(v));
    return v;
}

/* Measurements should last at least ~0.1 s (5 M cycles).  The original
   50000 runs take ~750 M cycles (~15 s) on this core — far too slow for
   RTL fix iterations.  4000 runs take ~60 M cycles (~1.2 s): well
   above Too_Small_Time (5 M) with >10x margin, so the auto-scale loop
   completes in one pass and the measured result is valid. */
#define Too_Small_Time (HZ / 10UL)
#define NUMBER_OF_RUNS 4000

#define Mic_secs_Per_Second 1000000.0   /* (unused; results computed in int) */

#ifdef  NOSTRUCTASSIGN
#error "NOSTRUCTASSIGN not supported"
#else
#define structassign(d, s)      d = s
#endif

/* ------------------------------------------------------------------ */
/* Types (from the original)                                           */
/* ------------------------------------------------------------------ */
typedef enum { Ident_1, Ident_2, Ident_3, Ident_4, Ident_5 } Enumeration;

#define Null 0
#define true  1
#define false 0

typedef int     One_Thirty;
typedef int     One_Fifty;
typedef char    Capital_Letter;
typedef int     Boolean;
typedef char    Str_30 [31];
typedef int     Arr_1_Dim [50];
typedef int     Arr_2_Dim [50] [50];

typedef struct record
{
    struct record *Ptr_Comp;
    Enumeration    Discr;
    union {
          struct {
                  Enumeration Enum_Comp;
                  int         Int_Comp;
                  char        Str_Comp [31];
                  } var_1;
          struct {
                  Enumeration E_Comp_2;
                  char        Str_2_Comp [31];
                  } var_2;
          struct {
                  char        Ch_1_Comp;
                  char        Ch_2_Comp;
                  } var_3;
          } variant;
} Rec_Type, *Rec_Pointer;

/* ------------------------------------------------------------------ */
/* Global variables (from the original)                                */
/* ------------------------------------------------------------------ */
Rec_Pointer     Ptr_Glob,
                Next_Ptr_Glob;
int             Int_Glob;
Boolean         Bool_Glob;
char            Ch_1_Glob,
                Ch_2_Glob;
int             Arr_1_Glob [50];
int             Arr_2_Glob [50] [50];

/* Static records (replaces malloc in the original) */
static Rec_Type rec_a;
static Rec_Type rec_b;

#define REG register
Boolean Reg = true;

Boolean Done;

unsigned long   Begin_Time,
                End_Time,
                User_Time;

/* ------------------------------------------------------------------ */
/* Forward declarations                                                */
/* ------------------------------------------------------------------ */
static void Proc_1(Rec_Pointer Ptr_Val_Par);
static void Proc_2(One_Fifty *Int_Par_Ref);
static void Proc_3(Rec_Pointer *Ptr_Ref_Par);
static void Proc_4(void);
static void Proc_5(void);
static void Proc_6(Enumeration Enum_Val_Par, Enumeration *Enum_Ref_Par);
static void Proc_7(One_Fifty Int_1_Par_Val, One_Fifty Int_2_Par_Val,
                   One_Fifty *Int_Par_Ref);
static void Proc_8(Arr_1_Dim Arr_1_Par_Ref, Arr_2_Dim Arr_2_Par_Ref,
                   int Int_1_Par_Val, int Int_2_Par_Val);
static Enumeration Func_1(Capital_Letter Ch_1_Par_Val,
                          Capital_Letter Ch_2_Par_Val);
static Boolean Func_2(Str_30 Str_1_Par_Ref, Str_30 Str_2_Par_Ref);
static Boolean Func_3(Enumeration Enum_Par_Val);

/* ------------------------------------------------------------------ */
/* main — benchmark driver (adapted from the original)                 */
/* ------------------------------------------------------------------ */
void main(void)
{
        One_Fifty       Int_1_Loc;
  REG   One_Fifty       Int_2_Loc;
        One_Fifty       Int_3_Loc;
  REG   char            Ch_Index;
        Enumeration     Enum_Loc;
        Str_30          Str_1_Loc;
        Str_30          Str_2_Loc;
  REG   int             Run_Index;
  REG   int             Number_Of_Runs;
        unsigned long long us_x10;      /* microseconds per run * 10 */
        unsigned long long dhry_per_sec;

  // 50 MHz SoC clock / (16 * 115200) ≈ 27
  uart_init(27);

  Number_Of_Runs = NUMBER_OF_RUNS;

  /* Initializations */

  Next_Ptr_Glob = &rec_a;
  Ptr_Glob      = &rec_b;

  Ptr_Glob->Ptr_Comp                    = Next_Ptr_Glob;
  Ptr_Glob->Discr                       = Ident_1;
  Ptr_Glob->variant.var_1.Enum_Comp     = Ident_3;
  Ptr_Glob->variant.var_1.Int_Comp      = 40;
  my_strcpy (Ptr_Glob->variant.var_1.Str_Comp,
             "DHRYSTONE PROGRAM, SOME STRING");
  my_strcpy (Str_1_Loc, "DHRYSTONE PROGRAM, 1'ST STRING");

  Arr_2_Glob [8][7] = 10;

  printf ("\n");
  printf ("Dhrystone Benchmark, Version %s\n", Version);
  if (Reg)
  {
    printf ("Program compiled with 'register' attribute\n");
  }
  else
  {
    printf ("Program compiled without 'register' attribute\n");
  }
  printf ("Using CP0 Count register, HZ=%d\n", (int)HZ);
  printf ("\n");

  Done = false;
  while (!Done) {

    printf ("Trying %d runs through Dhrystone:\n", Number_Of_Runs);

    /***************/
    /* Start timer */
    /***************/

    Begin_Time = read_count();

    for (Run_Index = 1; Run_Index <= Number_Of_Runs; ++Run_Index)
    {

      Proc_5();
      Proc_4();
      Int_1_Loc = 2;
      Int_2_Loc = 3;
      my_strcpy (Str_2_Loc, "DHRYSTONE PROGRAM, 2'ND STRING");
      Enum_Loc = Ident_2;
      Bool_Glob = ! Func_2 (Str_1_Loc, Str_2_Loc);
      while (Int_1_Loc < Int_2_Loc)
      {
        Int_3_Loc = 5 * Int_1_Loc - Int_2_Loc;
        Proc_7 (Int_1_Loc, Int_2_Loc, &Int_3_Loc);
        Int_1_Loc += 1;
      }
      Proc_8 (Arr_1_Glob, Arr_2_Glob, Int_1_Loc, Int_3_Loc);
      Proc_1 (Ptr_Glob);
      for (Ch_Index = 'A'; Ch_Index <= Ch_2_Glob; ++Ch_Index)
      {
        if (Enum_Loc == Func_1 (Ch_Index, 'C'))
          {
          Proc_6 (Ident_1, &Enum_Loc);
          my_strcpy (Str_2_Loc, "DHRYSTONE PROGRAM, 3'RD STRING");
          Int_2_Loc = Run_Index;
          Int_Glob = Run_Index;
          }
      }
      Int_2_Loc = Int_2_Loc * Int_1_Loc;
      Int_1_Loc = Int_2_Loc / Int_3_Loc;
      Int_2_Loc = 7 * (Int_2_Loc - Int_3_Loc) - Int_1_Loc;
      Proc_2 (&Int_1_Loc);

    } /* loop "for Run_Index" */

    /**************/
    /* Stop timer */
    /**************/

    End_Time = read_count();

    User_Time = End_Time - Begin_Time;

    if (User_Time < Too_Small_Time)
    {
      printf ("Measured time too small to obtain meaningful results\n");
      Number_Of_Runs = Number_Of_Runs * 10;
      printf ("\n");
    } else Done = true;
  }

  /* Verification values (should match the originals) */
  printf ("Final values of the variables used in the benchmark:\n");
  printf ("\n");
  printf ("Int_Glob:            %d\n", Int_Glob);
  printf ("        should be:   %d\n", 5);
  printf ("Bool_Glob:           %d\n", Bool_Glob);
  printf ("        should be:   %d\n", 1);
  printf ("Ch_1_Glob:           %c\n", Ch_1_Glob);
  printf ("        should be:   %c\n", 'A');
  printf ("Ch_2_Glob:           %c\n", Ch_2_Glob);
  printf ("        should be:   %c\n", 'B');
  printf ("Arr_1_Glob[8]:       %d\n", Arr_1_Glob[8]);
  printf ("        should be:   %d\n", 7);
  printf ("Arr_2_Glob[8][7]:    %d\n", Arr_2_Glob[8][7]);
  printf ("        should be:   Number_Of_Runs + 10\n");
  printf ("Ptr_Glob->\n");
  printf ("  Ptr_Comp:          %d\n", (int)(unsigned long)Ptr_Glob->Ptr_Comp);
  printf ("        should be:   (implementation-dependent)\n");
  printf ("  Discr:             %d\n", Ptr_Glob->Discr);
  printf ("        should be:   %d\n", 0);
  printf ("  Enum_Comp:         %d\n", Ptr_Glob->variant.var_1.Enum_Comp);
  printf ("        should be:   %d\n", 2);
  printf ("  Int_Comp:          %d\n", Ptr_Glob->variant.var_1.Int_Comp);
  printf ("        should be:   %d\n", 17);
  printf ("  Str_Comp:          %s\n", Ptr_Glob->variant.var_1.Str_Comp);
  printf ("        should be:   DHRYSTONE PROGRAM, SOME STRING\n");
  printf ("Next_Ptr_Glob->\n");
  printf ("  Ptr_Comp:          %d\n", (int)(unsigned long)Next_Ptr_Glob->Ptr_Comp);
  printf ("        should be:   (implementation-dependent), same as above\n");
  printf ("  Discr:             %d\n", Next_Ptr_Glob->Discr);
  printf ("        should be:   %d\n", 0);
  printf ("  Enum_Comp:         %d\n", Next_Ptr_Glob->variant.var_1.Enum_Comp);
  printf ("        should be:   %d\n", 1);
  printf ("  Int_Comp:          %d\n", Next_Ptr_Glob->variant.var_1.Int_Comp);
  printf ("        should be:   %d\n", 18);
  printf ("  Str_Comp:          %s\n", Next_Ptr_Glob->variant.var_1.Str_Comp);
  printf ("        should be:   DHRYSTONE PROGRAM, SOME STRING\n");
  printf ("Int_1_Loc:           %d\n", Int_1_Loc);
  printf ("        should be:   %d\n", 5);
  printf ("Int_2_Loc:           %d\n", Int_2_Loc);
  printf ("        should be:   %d\n", 13);
  printf ("Int_3_Loc:           %d\n", Int_3_Loc);
  printf ("        should be:   %d\n", 7);
  printf ("Enum_Loc:            %d\n", Enum_Loc);
  printf ("        should be:   %d\n", 1);
  printf ("Str_1_Loc:           %s\n", Str_1_Loc);
  printf ("        should be:   DHRYSTONE PROGRAM, 1'ST STRING\n");
  printf ("Str_2_Loc:           %s\n", Str_2_Loc);
  printf ("        should be:   DHRYSTONE PROGRAM, 2'ND STRING\n");
  printf ("\n");

  /* Results: integer math (printf has no %f) */
  /* us_x10 = User_Time * 1e7 / (HZ * Number_Of_Runs)  (us * 10)  */
  us_x10 = (unsigned long long)User_Time * 10000000ULL
           / ((unsigned long long)HZ * (unsigned long long)Number_Of_Runs);
  dhry_per_sec = (unsigned long long)HZ * (unsigned long long)Number_Of_Runs
                 / (unsigned long long)User_Time;

  printf ("Microseconds for one run through Dhrystone: ");
  printf ("%d.%d\n", (int)(us_x10 / 10ULL), (int)(us_x10 % 10ULL));
  printf ("Dhrystones per Second:                      ");
  printf ("%d\n", (int)dhry_per_sec);
  printf ("\n");

  uart_flush();                /* drain TX before PASS (TB finishes on magic write) */

  volatile unsigned long *magic = (volatile unsigned long *)0xB0000000UL;
  *magic = 1UL;                /* PASS */
  for (;;) ;
}

/* ------------------------------------------------------------------ */
/* Benchmark procedures (from the original, unchanged logic)           */
/* ------------------------------------------------------------------ */

static void Proc_1 (Rec_Pointer Ptr_Val_Par)
{
  REG Rec_Pointer Next_Record = Ptr_Val_Par->Ptr_Comp;

  structassign (*Ptr_Val_Par->Ptr_Comp, *Ptr_Glob);
  Ptr_Val_Par->variant.var_1.Int_Comp = 5;
  Next_Record->variant.var_1.Int_Comp
        = Ptr_Val_Par->variant.var_1.Int_Comp;
  Next_Record->Ptr_Comp = Ptr_Val_Par->Ptr_Comp;
  Proc_3 (&Next_Record->Ptr_Comp);
  if (Next_Record->Discr == Ident_1)
  {
    Next_Record->variant.var_1.Int_Comp = 6;
    Proc_6 (Ptr_Val_Par->variant.var_1.Enum_Comp,
           &Next_Record->variant.var_1.Enum_Comp);
    Next_Record->Ptr_Comp = Ptr_Glob->Ptr_Comp;
    Proc_7 (Next_Record->variant.var_1.Int_Comp, 10,
           &Next_Record->variant.var_1.Int_Comp);
  }
  else /* not executed */
    structassign (*Ptr_Val_Par, *Ptr_Val_Par->Ptr_Comp);
} /* Proc_1 */


static void Proc_2 (One_Fifty *Int_Par_Ref)
{
  One_Fifty  Int_Loc;
  Enumeration   Enum_Loc;

  Int_Loc = *Int_Par_Ref + 10;
  do /* executed once */
    if (Ch_1_Glob == 'A')
    {
      Int_Loc -= 1;
      *Int_Par_Ref = Int_Loc - Int_Glob;
      Enum_Loc = Ident_1;
    } /* if */
  while (Enum_Loc != Ident_1); /* true */
} /* Proc_2 */


static void Proc_3 (Rec_Pointer *Ptr_Ref_Par)
{
  if (Ptr_Glob != Null)
    *Ptr_Ref_Par = Ptr_Glob->Ptr_Comp;
  Proc_7 (10, Int_Glob, &Ptr_Glob->variant.var_1.Int_Comp);
} /* Proc_3 */


static void Proc_4 (void)
{
  Boolean Bool_Loc;

  Bool_Loc = Ch_1_Glob == 'A';
  Bool_Glob = Bool_Loc | Bool_Glob;
  Ch_2_Glob = 'B';
} /* Proc_4 */


static void Proc_5 (void)
{
  Ch_1_Glob = 'A';
  Bool_Glob = false;
} /* Proc_5 */


static void Proc_6 (Enumeration Enum_Val_Par, Enumeration *Enum_Ref_Par)
{
  *Enum_Ref_Par = Enum_Val_Par;
  if (! Func_3 (Enum_Val_Par))
    *Enum_Ref_Par = Ident_4;
  switch (Enum_Val_Par)
  {
    case Ident_1:
      *Enum_Ref_Par = Ident_1;
      break;
    case Ident_2:
      if (Int_Glob > 100)
        *Enum_Ref_Par = Ident_1;
      else *Enum_Ref_Par = Ident_4;
      break;
    case Ident_3: /* executed */
      *Enum_Ref_Par = Ident_2;
      break;
    case Ident_4: break;
    case Ident_5:
      *Enum_Ref_Par = Ident_3;
      break;
  } /* switch */
} /* Proc_6 */


static void Proc_7 (One_Fifty Int_1_Par_Val, One_Fifty Int_2_Par_Val,
                    One_Fifty *Int_Par_Ref)
{
  One_Fifty Int_Loc;

  Int_Loc = Int_1_Par_Val + 2;
  *Int_Par_Ref = Int_2_Par_Val + Int_Loc;
} /* Proc_7 */


static void Proc_8 (Arr_1_Dim Arr_1_Par_Ref, Arr_2_Dim Arr_2_Par_Ref,
                    int Int_1_Par_Val, int Int_2_Par_Val)
{
  REG One_Fifty Int_Index;
  REG One_Fifty Int_Loc;

  Int_Loc = Int_1_Par_Val + 5;
  Arr_1_Par_Ref [Int_Loc] = Int_2_Par_Val;
  Arr_1_Par_Ref [Int_Loc+1] = Arr_1_Par_Ref [Int_Loc];
  Arr_1_Par_Ref [Int_Loc+30] = Int_Loc;
  for (Int_Index = Int_Loc; Int_Index <= Int_Loc+1; ++Int_Index)
    Arr_2_Par_Ref [Int_Loc] [Int_Index] = Int_Loc;
  Arr_2_Par_Ref [Int_Loc] [Int_Loc-1] += 1;
  Arr_2_Par_Ref [Int_Loc+20] [Int_Loc] = Arr_1_Par_Ref [Int_Loc];
  Int_Glob = 5;
} /* Proc_8 */


static Enumeration Func_1 (Capital_Letter Ch_1_Par_Val,
                           Capital_Letter Ch_2_Par_Val)
{
  Capital_Letter        Ch_1_Loc;
  Capital_Letter        Ch_2_Loc;

  Ch_1_Loc = Ch_1_Par_Val;
  Ch_2_Loc = Ch_1_Loc;
  if (Ch_2_Loc != Ch_2_Par_Val)
    return (Ident_1);
  else  /* not executed */
  {
    Ch_1_Glob = Ch_1_Loc;
    return (Ident_2);
   }
} /* Func_1 */


static Boolean Func_2 (Str_30 Str_1_Par_Ref, Str_30 Str_2_Par_Ref)
{
  REG One_Thirty        Int_Loc;
      Capital_Letter    Ch_Loc;

  Int_Loc = 2;
  while (Int_Loc <= 2) /* loop body executed once */
    if (Func_1 (Str_1_Par_Ref[Int_Loc],
                Str_2_Par_Ref[Int_Loc+1]) == Ident_1)
    {
      Ch_Loc = 'A';
      Int_Loc += 1;
    } /* if, while */
  if (Ch_Loc >= 'W' && Ch_Loc < 'Z')
    Int_Loc = 7;
  if (Ch_Loc == 'R')
    return (true);
  else /* executed */
  {
    if (my_strcmp (Str_1_Par_Ref, Str_2_Par_Ref) > 0)
    {
      Int_Loc += 7;
      Int_Glob = Int_Loc;
      return (true);
    }
    else /* executed */
      return (false);
  } /* if Ch_Loc */
} /* Func_2 */


static Boolean Func_3 (Enumeration Enum_Par_Val)
{
  Enumeration Enum_Loc;

  Enum_Loc = Enum_Par_Val;
  if (Enum_Loc == Ident_3)
    return (true);
  else /* not executed */
    return (false);
} /* Func_3 */
