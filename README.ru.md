# Бенчмарк ЯП по дереву O(log n)

[English](README.md) | Русский

> **Story**: как-то раз я решил спросить у GPT как там дела у Pascal, какое его современное развитие, можно ли писать Backend на Pascal, и к моему удивлению оказалось, что да! Моментально мне стало интересно какая же у него скорость, и я решил проверить это сам



Задача: построить большое несбалансированное бинарное дерево поиска из строк, выполнить много операций поиска/вставки.
- 1 200 000 операций
- 24 символа длина строки
- словарь: 0-9Aa-Zz

## Freepascal 
build str: `fpc -O3 -XX fp.pas`

Я там закомментил строку оптимизации, Паскаль по идее может быть еще быстрее

```fpc
{$optimization LEVEL1}
{$optimization LEVEL2}
{$optimization LEVEL3}
{$optimization NOLEVEL1}   // выключить какую-то
{$optimization LOOPUNROLL}
{$optimization CSE}        // common subexpression elimination
{$optimization DFA}        // data flow analysis
...
```
Также можно включить флаги `-O4` для агрессивной оптимизации, `-Xs` для размера поменьше

Под Linux `fp.pas` собирается без изменений той же строкой (FPC 3.2.2)

## Rust
build str type A: `rustc -O rust.rs -C target-cpu=native`
build str type B:
  - `cargo init --bin`
  - в `Cargo.toml` добавить
```toml
[dependencies]
rand = "0.8"
```
  - `cargo run --release`

## Python

CPython: `python -O py.py` или без assertions и проверок: `python -OO py.py`
PyPy: `pypy3 --jit threshold=500,vec=1 py.py`

## Javascript
Node: `node --turbo-fast-api-calls --no-lazy js.js`
Bun: `bun run js.js`

## Go

build str: `go build -o go.exe -ldflags="-s -w" -gcflags="-l" go.go`

## С
build str: `C:\mingw64\bin\gcc c.c -o .\c.exe -O3 -march=haswell -mtune=haswell -funroll-loops -s -mavx2 -fomit-frame-pointer`

## C++
build str: внутри файла, но я билдил через Visual Studio

## NASM

build str [1/2]: `nasm.exe -f win64 nasm.asm -o nasm.obj`
build str [2/2]: `gcc nasm.obj -o nasm_build.exe -static -O2 -lkernel32 -luser32 -lmsvcrt`

Linux x86-64: `nasm_linux.asm` — порт под System V ABI. Алгоритм тот же, поменялись соглашение о вызовах и системные вызовы (`write`, `clock_gettime` вместо WinAPI)
- build str [1/2]: `nasm -f elf64 nasm_linux.asm -o nasm_linux.o`
- build str [2/2]: `gcc nasm_linux.o -o nasm_linux -s`

В `nasm.asm` был баг: `generate_random_string` затирает `rdx`, где лежит выбор операции 0..9, и выбор шёл по последнему символу строки. Поэтому вставок было ~3% вместо 20%, и Windows-версия делала меньше работы, чем остальные. Исправлено в обоих файлах. Linux-версию сверил с эталоном на одном и том же зерне: число узлов совпало (1 440 636, с багом было бы 1 238 710). Windows-результат NASM ниже получен до исправления

## Rattle

Порт `cpp.cpp` на [Rattle](https://github.com/anthropics/rattle), в Rust-диалекте (`#![dialect(Rust)]`), с тем же `mt19937_64`. Код лежит в `rattle/src/main.rt`. При сборке компилятор проверяет вердикт: программа безопасна по памяти, а переполнения не тихие, а с аварийным завершением.

Rattle работает только на x86-64 Linux с AVX2, поэтому в Windows-результатах его нет — смотри [замеры на Linux](#замеры-на-linux). Готовый `tree_bench` под Linux лежит в [релизах](https://github.com/Kulikov2001/lang-tree-bench/releases).

Компилятора в готовом виде у Anthropic нет. Варианты:
- собрать самому: `./bootstrap.sh` в репозитории Rattle. Авторы пишут 4–6 часов на 12 ядрах и 32 ГБ RAM; у меня на VPS с 16 vCPU вышло 3 ч 20 мин и пик 16 ГБ;
- взять мою неофициальную сборку из [Kulikov2001/rattle](https://github.com/Kulikov2001/rattle/releases/latest) и положить её в `rattle/build/rattle` репозитория Rattle на коммите `3237c14`.

Репозиторий Rattle должен лежать рядом с этим (`../rattle`), иначе поправьте путь в `rattle/MODULE.bazel` и `rattle/.bazelrc`.

build str (O3, с вердиктом о безопасности): из папки `rattle/` выполнить `bazel build :tree_bench`, затем запустить `./bazel-bin/tree_bench`

build str (быстро, без доказательств): из папки `rattle/` внутри репозитория Rattle
```sh
bazel build --output_groups=code //library/{core,os,access,heap,global,alloc,std}
build/rattle build --unproved --crate-name tree_bench --output build/tree_bench \
    --library-crates core,os,access,heap,global,alloc,std \
    $(for c in core os access heap global alloc std; do echo $c=bazel-bin/library/$c/$c.rti; done) \
    tree_bench=../../lang-tree-bench/rattle/src/main.rt,core,std
```

Мое железо: 
- OS: Windows 10 x64 22H2
- CPU: Intel Core i7-4870MQ (Haswell) 4 core +HyperThreading +Virtualization -SpeedStep
- RAM: DDR3L 16gb
- SSD
- Рабочая ОС, не чистые замеры

Мои результаты:
N) Lang (Best/Worst [sec], kB)
1) C++ 	      (2.88/3.27, 21kB)
2) NASM       (3.72/4.28, 62kB) (до исправления бага со вставками, нужно перемерить)
3) Rust       (4.38/4.49, 180kB)
4) Go 	      (5.03/5.76, 1 589 kB)
5) C 	      (5.26/5.59, 63kB)
6) FreePascal (5.89/6.48, 92kB)
7) Bun 	      (8.8/8.97, 3kB)
8) PyPy --jit (9.04,9.69, 3kB)
9) Node       (9.21/9.26, 3kB) (флаги не повлияли на тест, кроме `--optimize-for-size` — негативно, ~+3.5сек)
10) Python -O  (19.07/19.07, 3kB)
11) Python -OO (19.94/23.84. 3kB)

## Замеры на Linux

Те же исходники, собранные под Linux. Каждый круг запускает все программы по очереди, кругов 7. В таблицах время в секундах: лучшее, худшее и медиана. Место — по медиане, размер — как собрано.

Компилируемые языки (C++, C, NASM, Rust, Rattle, Go, FreePascal) мерил одним заходом, скриптовые (Node, Bun, PyPy, Python) — в предыдущем заходе на той же машине. На .14 повторный заход совпал с первым в пределах 1–2%, на VPS разброс между заходами до 7%: Rust и Rattle там меняются местами.

build str под Linux:
- C++: `g++ cpp.cpp -o cpp -O3 -march=native -s`
- C: `gcc c.c -o c -O3 -march=native -mtune=native -funroll-loops -s -fomit-frame-pointer`
- NASM: `nasm -f elf64 nasm_linux.asm -o nasm_linux.o` и `gcc nasm_linux.o -o nasm_linux -s`
- Rust: `cargo build --release` с `RUSTFLAGS="-C target-cpu=native"` (для .14 — `target-cpu=haswell`)
- Go: `go build -o go -ldflags="-s -w" -gcflags="-l" go.go`
- FreePascal: `fpc -O3 -XX fp.pas`
- Rattle: `bazel build :tree_bench` (см. выше)
- Node, Bun, PyPy, Python — те же флаги, что и на Windows

### VPS: AMD Ryzen 9 9950X

- CPU: AMD Ryzen 9 9950X (Zen 5) 4.3–5.7 GHz, 16 vCPU
- RAM: 31 GiB
- OS: Ubuntu 24.04.1, ядро 6.8 (виртуальная машина KVM)
- GCC 13.3, NASM 2.16.01, FPC 3.2.2, Rattle `3237c14`, Rust nightly-2026-08-15, Go 1.27.5, Node 26.15.1, Bun 1.5.0, PyPy 8.1.1 (3.12), CPython 3.12.3

| # | Язык | Лучшее | Худшее | Медиана | Размер |
|---|---|---|---|---|---|
| 1 | C++ | 2.41 | 2.79 | 2.69 | 22 kB |
| 2 | NASM | 4.07 | 4.29 | 4.11 | 14 kB |
| 3 | Rust | 4.25 | 4.51 | 4.35 | 488 kB |
| 4 | Rattle | 4.39 | 4.99 | 4.66 | 231 kB |
| 5 | FreePascal | 5.68 | 6.09 | 5.88 | 280 kB |
| 6 | Go | 5.86 | 6.27 | 6.04 | 1 588 kB |
| 7 | C | 6.47 | 6.95 | 6.79 | 18 kB |
| 8 | Node | 8.22 | 8.91 | 8.60 | 2 kB |
| 9 | PyPy --jit | 9.78 | 10.46 | 10.01 | 2 kB |
| 10 | Bun | 10.55 | 11.53 | 11.02 | 2 kB |
| 11 | Python -O | 16.15 | 17.05 | 16.49 | 2 kB |
| 12 | Python -OO | 16.32 | 17.26 | 16.67 | 2 kB |

### Ноутбук: Intel Core i7-4810MQ

- CPU: Intel Core i7-4810MQ (Haswell) 2.8–3.8 GHz, 4 ядра / 8 потоков
- RAM: DDR3L 16 GB
- OS: Linux Mint 22.3, ядро 7.0
- Рабочая ОС, не чистые замеры
- Те же версии, что на VPS; C и C++ собраны на этой машине

| # | Язык | Лучшее | Худшее | Медиана | Размер |
|---|---|---|---|---|---|
| 1 | C++ | 1.91 | 1.95 | 1.93 | 18 kB |
| 2 | Rattle | 2.75 | 2.86 | 2.79 | 231 kB |
| 3 | NASM | 2.79 | 2.90 | 2.80 | 14 kB |
| 4 | Rust | 3.00 | 3.08 | 3.03 | 488 kB |
| 5 | C | 4.04 | 4.10 | 4.08 | 18 kB |
| 6 | Go | 4.24 | 4.40 | 4.32 | 1 588 kB |
| 7 | FreePascal | 5.46 | 5.53 | 5.51 | 280 kB |
| 8 | Node | 7.33 | 7.75 | 7.50 | 2 kB |
| 9 | PyPy --jit | 7.48 | 7.64 | 7.54 | 2 kB |
| 10 | Bun | 7.52 | 7.70 | 7.55 | 2 kB |
| 11 | Python -O | 15.70 | 15.84 | 15.75 | 2 kB |
| 12 | Python -OO | 15.63 | 15.94 | 15.83 | 2 kB |

### Почему 9950X проиграл ноутбуку 2014 года

Ядро на VPS как раз быстрое, а медленная там память. Замерил отдельной программкой: частоту — цепочкой зависимых `imul`, задержку памяти — случайным обходом указателей по буферу:

| | VPS 9950X | i7-4810MQ |
|---|---|---|
| Частота ядра под нагрузкой | 5.2 GHz | 3.65 GHz |
| Steal time (ядро отнимают соседи) | 0% | 0% |
| Задержка памяти, буфер 128 МБ | 171 нс | 82 нс |
| Задержка памяти, буфер 512 МБ | 261 нс | 85 нс |
| То же, 512 МБ на страницах 2 МБ | 156 нс | 73 нс |

Дерево здесь — 1.4 млн узлов и столько же строк, больше 100 МБ, разбросанных по куче. Каждый шаг поиска ждёт загрузки следующего узла из памяти, так что время почти целиком уходит на задержку памяти, а не на вычисления. На VPS она в 2–3 раза больше: в виртуальной машине адрес транслируется дважды (гостевые и хостовые таблицы страниц), промах TLB стоит дороже, а из L3 виртуалке достаётся мало: у 9950X 32 МБ L3 на кристалл, но на буфере 32 МБ задержка на VPS уже 151 нс, как у оперативки. Python страдает так же: у него тоже 1.4 млн объектов в куче. Отсюда и разрыв.
