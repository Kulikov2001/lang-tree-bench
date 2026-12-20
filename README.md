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

## Linux measurements

The same sources, built for Linux. Each round runs every program in turn, and there are 7 rounds. The tables give times in seconds: best, worst and median. The rank is by median, and the size is as built.

The compiled languages (C++, C, NASM, Rust, Rattle, Go, FreePascal) were measured in one session, and the scripting ones (Node, Bun, PyPy, Python) in an earlier session on the same machine. On the laptop a repeat session matched the first within 1–2%. On the VPS sessions differ by up to 7%, and Rust and Rattle swap places there.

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
| 1 | C++ | 2.41 | 2.79 | 2.69 | 22 kB |
| 2 | NASM | 4.07 | 4.29 | 4.11 | 14 kB |
| 3 | Rust | 4.25 | 4.51 | 4.35 | 488 kB |
| 4 | Rattle | 4.39 | 4.99 | 4.66 | 231 kB |
| 5 | FreePascal | 5.68 | 6.09 | 5.88 | 280 kB |
| 6 | Go | 5.86 | 6.27 | 6.04 | 1,588 kB |
| 7 | C | 6.47 | 6.95 | 6.79 | 18 kB |
| 8 | Node | 8.22 | 8.91 | 8.60 | 2 kB |
| 9 | PyPy --jit | 9.78 | 10.46 | 10.01 | 2 kB |
| 10 | Bun | 10.55 | 11.53 | 11.02 | 2 kB |
| 11 | Python -O | 16.15 | 17.05 | 16.49 | 2 kB |
| 12 | Python -OO | 16.32 | 17.26 | 16.67 | 2 kB |

### Laptop: Intel Core i7-4810MQ

- CPU: Intel Core i7-4810MQ (Haswell) 2.8–3.8 GHz, 4 cores / 8 threads
- RAM: DDR3L 16 GB
- OS: Linux Mint 22.3, kernel 7.0
- My everyday OS, so not clean measurements
- The same versions as on the VPS. C and C++ were built on this machine

| # | Language | Best | Worst | Median | Size |
|---|---|---|---|---|---|
| 1 | C++ | 1.91 | 1.95 | 1.93 | 18 kB |
| 2 | Rattle | 2.75 | 2.86 | 2.79 | 231 kB |
| 3 | NASM | 2.79 | 2.90 | 2.80 | 14 kB |
| 4 | Rust | 3.00 | 3.08 | 3.03 | 488 kB |
| 5 | C | 4.04 | 4.10 | 4.08 | 18 kB |
| 6 | Go | 4.24 | 4.40 | 4.32 | 1,588 kB |
| 7 | FreePascal | 5.46 | 5.53 | 5.51 | 280 kB |
| 8 | Node | 7.33 | 7.75 | 7.50 | 2 kB |
| 9 | PyPy --jit | 7.48 | 7.64 | 7.54 | 2 kB |
| 10 | Bun | 7.52 | 7.70 | 7.55 | 2 kB |
| 11 | Python -O | 15.70 | 15.84 | 15.75 | 2 kB |
| 12 | Python -OO | 15.63 | 15.94 | 15.83 | 2 kB |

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
