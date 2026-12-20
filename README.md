# Programming language benchmark: binary search tree, O(log n)

English | [Русский](README.ru.md)

> **Story**: one day I asked GPT how Pascal is doing these days. Has it kept evolving, and can you write a backend in it? To my surprise, the answer was yes! I immediately wanted to know how fast it is, and decided to check for myself.



The task: build a large unbalanced binary search tree of strings, then run many search/insert operations.
- 1,200,000 operations
- strings of 24 characters
- alphabet: 0-9Aa-Zz

## Freepascal 
build str: `fpc -O3 -XX fp.pas`

I commented out the optimization line there. In theory Pascal can be even faster:

```fpc
{$optimization LEVEL1}
{$optimization LEVEL2}
{$optimization LEVEL3}
{$optimization NOLEVEL1}   // turn one of them off
{$optimization LOOPUNROLL}
{$optimization CSE}        // common subexpression elimination
{$optimization DFA}        // data flow analysis
...
```
You can also add `-O4` for aggressive optimization, and `-Xs` for a smaller binary.

On Linux, `fp.pas` builds unchanged with the same command (FPC 3.2.2).

## Rust
build str type A: `rustc -O rust.rs -C target-cpu=native`
build str type B:
  - `cargo init --bin`
  - add to `Cargo.toml`:
```toml
[dependencies]
rand = "0.8"
```
  - `cargo run --release`

## Python

CPython: `python -O py.py`, or without asserts and checks: `python -OO py.py`
PyPy: `pypy3 --jit threshold=500,vec=1 py.py`

## Javascript
Node: `node --turbo-fast-api-calls --no-lazy js.js`
Bun: `bun run js.js`

## Go

build str: `go build -o go.exe -ldflags="-s -w" -gcflags="-l" go.go`

## C
build str: `C:\mingw64\bin\gcc c.c -o .\c.exe -O3 -march=haswell -mtune=haswell -funroll-loops -s -mavx2 -fomit-frame-pointer`

## C++
build str: in the file itself, but I built it with Visual Studio

## NASM

build str [1/2]: `nasm.exe -f win64 nasm.asm -o nasm.obj`
build str [2/2]: `gcc nasm.obj -o nasm_build.exe -static -O2 -lkernel32 -luser32 -lmsvcrt`

Linux x86-64: `nasm_linux.asm` is a port to the System V ABI. The algorithm is the same. Only the calling convention and the system calls changed (`write` and `clock_gettime` instead of WinAPI).
- build str [1/2]: `nasm -f elf64 nasm_linux.asm -o nasm_linux.o`
- build str [2/2]: `gcc nasm_linux.o -o nasm_linux -s`

`nasm.asm` had a bug. `generate_random_string` clobbers `rdx`, which holds the operation choice 0..9, so the choice was taken from the last character of the string. As a result only ~3% of operations were inserts instead of 20%, and the Windows version did less work than the others. It is fixed in both files. I checked the Linux version against the reference on the same seed: the node count matched (1,440,636; with the bug it would be 1,238,710). The Windows NASM result below was measured before the fix.

## Rattle

A port of `cpp.cpp` to [Rattle](https://github.com/anthropics/rattle), in its Rust dialect (`#![dialect(Rust)]`), with the same `mt19937_64`. The code is in `rattle/src/main.rt`. The build checks the program's verdict: it is memory safe, and overflows are not silent but abort the program.

Rattle runs only on x86-64 Linux with AVX2, so it is missing from the Windows results. See [Linux measurements](#linux-measurements). A prebuilt Linux `tree_bench` is in [Releases](https://github.com/Kulikov2001/lang-tree-bench/releases).

Anthropic does not ship a prebuilt compiler. The options are:
- build it yourself with `./bootstrap.sh` in the Rattle repository. The authors quote 4–6 hours on 12 cores with 32 GB of RAM. On my VPS with 16 vCPU it took 3 h 20 min, with a 16 GB peak;
- take my unofficial build from [Kulikov2001/rattle](https://github.com/Kulikov2001/rattle/releases/latest) and put it at `rattle/build/rattle` in the Rattle repository at commit `3237c14`.

The Rattle repository has to sit next to this one (`../rattle`). Otherwise, fix the path in `rattle/MODULE.bazel` and `rattle/.bazelrc`.

build str (O3, with the safety verdict): in the `rattle/` folder run `bazel build :tree_bench`, then run `./bazel-bin/tree_bench`

build str (fast, no proofs): from the `rattle/` folder inside the Rattle repository
```sh
bazel build --output_groups=code //library/{core,os,access,heap,global,alloc,std}
build/rattle build --unproved --crate-name tree_bench --output build/tree_bench \
    --library-crates core,os,access,heap,global,alloc,std \
    $(for c in core os access heap global alloc std; do echo $c=bazel-bin/library/$c/$c.rti; done) \
    tree_bench=../../lang-tree-bench/rattle/src/main.rt,core,std
```

My hardware: 
- OS: Windows 10 x64 22H2
- CPU: Intel Core i7-4870MQ (Haswell) 4 cores +HyperThreading +Virtualization -SpeedStep
- RAM: DDR3L 16gb
- SSD
- My everyday OS, so not clean measurements

My results:

> Measured on the old sources: the search result was not used anywhere, so the C++ compiler may have dropped the search entirely (see [Checksum](#checksum)), and NASM had the insert bug. These need re-measuring.

N) Lang (Best/Worst [sec], kB)
1) C++ 	      (2.88/3.27, 21kB)
2) NASM       (3.72/4.28, 62kB) (before the insert bug was fixed, needs re-measuring)
3) Rust       (4.38/4.49, 180kB)
4) Go 	      (5.03/5.76, 1,589 kB)
5) C 	      (5.26/5.59, 63kB)
6) FreePascal (5.89/6.48, 92kB)
7) Bun 	      (8.8/8.97, 3kB)
8) PyPy --jit (9.04/9.69, 3kB)
9) Node       (9.21/9.26, 3kB) (flags made no difference, except `--optimize-for-size`, which made it worse by ~3.5 s)
10) Python -O  (19.07/19.07, 3kB)
11) Python -OO (19.94/23.84, 3kB)

## Checksum

Every version now adds up the search results into a checksum and prints it at the end, after the timer stops. Before, the result was simply discarded, and the search itself writes nothing to memory. A compiler that may assume every loop without side effects eventually terminates is then free to drop the search entirely, and searches are 80% of the operations. GCC does this for C++ by default (`-ffinite-loops`, from C++11 on), and Clang does it for both C and C++.

The checksum is always 0: a random 24-character key practically never matches a key in the tree (there are 62²⁴ possible keys), so the search finds nothing. But the compiler cannot know that, so it has to search.

Check on the laptop with the i7-4810MQ (GCC 13, Clang 18), median, s:

| Variant | Result discarded | Result used |
|---|---|---|
| C++, g++ | 1.93 | 3.24 |
| C++, clang++ | 2.00 | 3.58 |
| C, gcc | 4.12 | 4.10 |
| C, gcc `-ffinite-loops` | 2.55 | — |
| C, clang | 2.58 | 4.12 |

That explains C++ "winning" in the old measurements: without the checksum it is 2 times faster than C, with it only 20% faster. When the search is honest, gcc and clang are equal on C, and on C++ g++ is 10% faster than clang++. PGO (`-fprofile-use`) gave g++ nothing (1.94 vs 1.95): the test spends almost all its time waiting for memory.

## Linux measurements

The same sources, built for Linux. Each round runs every program in turn, and there are 7 rounds. The tables give times in seconds: best, worst and median. The rank is by median, and the size is as built.

All versions use the checksum, and all languages were measured in one session on each machine.

build str on Linux:
- C++: `g++ cpp.cpp -o cpp -O3 -march=native -s`
- C: `gcc c.c -o c -O3 -march=native -mtune=native -funroll-loops -s -fomit-frame-pointer`
- NASM: `nasm -f elf64 nasm_linux.asm -o nasm_linux.o` and `gcc nasm_linux.o -o nasm_linux -s`
- Rust: `cargo build --release` with `RUSTFLAGS="-C target-cpu=native"` (`target-cpu=haswell` for the laptop)
- Go: `go build -o go -ldflags="-s -w" -gcflags="-l" go.go`
- FreePascal: `fpc -O3 -XX fp.pas`
- Rattle: `bazel build :tree_bench` (see above)
- Node, Bun, PyPy, Python: the same flags as on Windows

### VPS: AMD Ryzen 9 9950X

- CPU: AMD Ryzen 9 9950X (Zen 5) 4.3–5.7 GHz, 16 vCPU
- RAM: 31 GiB
- OS: Ubuntu 24.04.1, kernel 6.8 (KVM virtual machine)
- GCC 13.3, NASM 2.16.01, FPC 3.2.2, Rattle `3237c14`, Rust nightly-2026-08-15, Go 1.27.5, Node 26.15.1, Bun 1.5.0, PyPy 8.1.1 (3.12), CPython 3.12.3

| # | Language | Best | Worst | Median | Size |
|---|---|---|---|---|---|
| 1 | NASM | 3.88 | 4.39 | 4.11 | 14 kB |
| 2 | Rust | 4.21 | 4.63 | 4.44 | 488 kB |
| 3 | Rattle | 4.19 | 4.80 | 4.61 | 232 kB |
| 4 | C++ | 4.52 | 5.04 | 4.77 | 22 kB |
| 5 | Go | 5.71 | 6.59 | 5.89 | 1,592 kB |
| 6 | FreePascal | 5.50 | 6.77 | 5.95 | 280 kB |
| 7 | C | 6.34 | 6.83 | 6.62 | 18 kB |
| 8 | Node | 8.15 | 9.53 | 8.60 | 2 kB |
| 9 | PyPy --jit | 9.52 | 10.63 | 10.30 | 2 kB |
| 10 | Bun | 10.67 | 11.69 | 11.16 | 2 kB |
| 11 | Python -OO | 15.99 | 19.07 | 16.87 | 2 kB |
| 12 | Python -O | 16.42 | 17.84 | 16.92 | 2 kB |

The first session on the VPS was spoiled by outside noise: in three rounds out of seven every language got 20–35% slower at once. The table shows a repeat session, in which the rounds are on average no more than 9% slower than the best times, with no common dips.

### Laptop: Intel Core i7-4810MQ

- CPU: Intel Core i7-4810MQ (Haswell) 2.8–3.8 GHz, 4 cores / 8 threads
- RAM: DDR3L 16 GB
- OS: Linux Mint 22.3, kernel 7.0
- My everyday OS, so not clean measurements
- The same versions as on the VPS. C and C++ were built on this machine

| # | Language | Best | Worst | Median | Size |
|---|---|---|---|---|---|
| 1 | Rattle | 2.75 | 2.85 | 2.80 | 232 kB |
| 2 | NASM | 2.80 | 2.90 | 2.83 | 14 kB |
| 3 | Rust | 2.99 | 3.08 | 3.06 | 488 kB |
| 4 | C++ | 3.20 | 3.35 | 3.23 | 22 kB |
| 5 | C | 4.04 | 4.58 | 4.09 | 18 kB |
| 6 | Go | 4.27 | 4.36 | 4.32 | 1,592 kB |
| 7 | FreePascal | 5.46 | 5.60 | 5.49 | 280 kB |
| 8 | Node | 7.35 | 7.75 | 7.53 | 2 kB |
| 9 | PyPy --jit | 7.51 | 7.65 | 7.57 | 2 kB |
| 10 | Bun | 7.52 | 7.66 | 7.60 | 2 kB |
| 11 | Python -O | 15.73 | 15.83 | 15.78 | 2 kB |
| 12 | Python -OO | 15.68 | 16.00 | 15.98 | 2 kB |

### Why a 9950X lost to a 2014 laptop

The core on the VPS is fast. It is the memory that is slow. I measured both with a separate small program: the clock with a chain of dependent `imul`s, and memory latency with a random pointer chase through a buffer:

| | VPS 9950X | i7-4810MQ |
|---|---|---|
| Core clock under load | 5.2 GHz | 3.65 GHz |
| Steal time (core taken by neighbours) | 0% | 0% |
| Memory latency, 128 MB buffer | 171 ns | 82 ns |
| Memory latency, 512 MB buffer | 261 ns | 85 ns |
| The same, 512 MB on 2 MB pages | 156 ns | 73 ns |

The tree here holds 1.4 million nodes and as many strings, over 100 MB scattered across the heap. Every search step waits for the next node to load from memory, so the time goes almost entirely to memory latency, not to computation. On the VPS that latency is 2–3 times higher, for two reasons. In a virtual machine every address is translated twice (guest and host page tables), so a TLB miss costs more. And the VM gets little of the L3 cache: the 9950X has 32 MB of L3 per die, yet with a 32 MB buffer the latency on the VPS is already 151 ns, the same as RAM. Python suffers the same way, since it also keeps 1.4 million objects on the heap. Hence the gap.

### Why Rattle comes first

It is the allocator, not the code. Rattle has its own allocator, modelled on mimalloc: it takes memory in 2 MB segments and asks the kernel for huge pages for them itself (`madvise(MADV_HUGEPAGE)`, 54 such calls under `strace`). The other languages go through glibc `malloc` on 4 KB pages. The tree takes about 100 MB. On 4 KB pages that is 25,000 pages, while the laptop's Haswell TLB holds about 1,100 entries, so almost every step down the tree is a TLB miss and a page-table walk. On 2 MB pages it is about 50 pages.

To compare the code itself, I put everyone on an equal footing in two ways:
- **all on 4 KB pages**: every program runs through the `nothp` wrapper (code below), which calls `prctl(PR_SET_THP_DISABLE)`. The setting survives `exec` and covers the whole process, whatever allocator it uses, so this mode is equal for all 12;
- **all on huge pages**: programs on glibc (C, C++, NASM, Rust) get the standard tunable `GLIBC_TUNABLES=glibc.malloc.hugetlb=1` (glibc 2.35+), and Rattle takes them itself. Go, FreePascal, Node, Bun, PyPy and CPython have no such switch: only the system-wide THP setting `always` puts them on huge pages, and that needs root. So they get a dash.

Laptop, all 28 variants mixed in every round, 5 rounds, median, s. Sorted by the 4 KB mode:

| # | Language | As is | All on huge pages | All on 4 KB pages |
|---|---|---|---|---|
| 1 | NASM | 2.92 | 2.62 | 2.94 |
| 2 | Rust | 3.15 | 2.88 | 3.18 |
| 3 | Rattle | 2.87 | 2.87 | 3.24 |
| 4 | C++ | 3.34 | 3.07 | 3.31 |
| 5 | C | 4.26 | 3.91 | 4.26 |
| 6 | Go | 4.48 | — | 4.47 |
| 7 | FreePascal | 5.79 | — | 5.75 |
| 8 | Node | 7.72 | — | 7.77 |
| 9 | PyPy --jit | 7.83 | — | 7.77 |
| 10 | Bun | 7.78 | — | 7.84 |
| 11 | Python -OO | 16.35 | — | 16.37 |
| 12 | Python -O | 16.31 | — | 16.38 |

Process memory 2 s after start (`/proc/<pid>/smaps_rollup`), MB. The slow languages have not finished the tree by then, so their "used" figure is below the full size. What matters here is how much of it is on huge pages:

| Language | Used, MB | On huge pages: as is | in huge pages mode | in 4 KB mode |
|---|---|---|---|---|
| NASM | 119 | 0 | 120 | 0 |
| Rust | 122 | 0 | 122 | 0 |
| Rattle | 102 | 98 | 98 | 0 |
| C++ | 138 | 0 | 136 | 0 |
| C | 113 | 0 | 110 | 0 |
| Go | 88 | 0 | — | 0 |
| FreePascal | 116 | 0 | — | 0 |
| Node | 185 | 0 | — | 0 |
| PyPy --jit | 165 | 0 | — | 0 |
| Bun | 172 | 0 | — | 0 |
| Python -OO | 71 | 0 | — | 0 |
| Python -O | 71 | 0 | — | 0 |

As is, only Rattle runs on huge pages. That is why the 4 KB mode changes nothing for the seven languages without a switch: they are on 4 KB pages anyway. Rattle is also denser: its blocks have no 16-byte header, unlike glibc's. Its ~100 MB is exactly the full tree: 1.44 million nodes of 48 bytes plus keys of 24 bytes come to 99 MiB. So it does build the whole tree, and the checksum keeps it from dropping the search.

On an equal footing NASM comes first. On 4 KB pages Rust, Rattle and C++ follow it, and on huge pages Rattle and Rust are level (2.87 and 2.88). Rattle is not ahead; it is in one group with Rust and C++.

On the VPS this session was hit by outside load again: some rounds were on average up to 30% slower than the best times, so I don't give absolute numbers from there. But the variants of one language ran back to back in every round, seconds apart, and the noise barely touches their ratio. Change relative to "as is", median over rounds:

| Language | huge pages: laptop | huge pages: VPS | 4 KB: laptop | 4 KB: VPS |
|---|---|---|---|---|
| NASM | −11% | −18% | +1% | −1% |
| Rust | −9% | −12% | +1% | −2% |
| Rattle | already on them | already on them | +13% | +15% |
| C++ | −8% | −16% | −1% | −2% |
| C | −8% | −12% | 0% | +2% |
| Go | — | — | 0% | +6% |
| FreePascal | — | — | −1% | −2% |
| Node | — | — | 0% | +3% |
| PyPy --jit | — | — | −1% | +1% |
| Bun | — | — | +1% | −1% |
| Python -OO | — | — | 0% | +1% |
| Python -O | — | — | 0% | +1% |

Huge pages help more on the VPS than on the laptop: in a virtual machine a TLB miss costs more (see above, why the 9950X lost to the laptop). Go got +6% in the 4 KB mode on the VPS, but as is it does not run on huge pages, so this is noise from this session.

The wrapper:

```c
// nothp.c: gcc -O2 nothp.c -o nothp && ./nothp ./tree_bench
#include <sys/prctl.h>
#include <unistd.h>

int main(int argc, char **argv) {
    prctl(PR_SET_THP_DISABLE, 1, 0, 0, 0);  // the setting survives exec
    execv(argv[1], argv + 1);
    return 1;
}
```

The main tables measure the languages as they are, with their standard runtimes, so Rattle's allocator rightly counts in its favour there. But they do not show that Rattle generates the fastest code.
