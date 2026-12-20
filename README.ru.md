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

> Получены на старых исходниках: результат поиска нигде не использовался, и компилятор C++ мог выбросить поиск целиком (см. [«Контрольная сумма»](#контрольная-сумма)), а в NASM был баг со вставками. Нужно перемерить.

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

## Контрольная сумма

Во всех версиях результат поиска складывается в контрольную сумму, и она печатается в конце, после остановки таймера. Раньше результат просто отбрасывался, а сам поиск ничего не пишет в память. Компилятору, которому разрешено считать, что любой цикл без побочных эффектов когда-нибудь завершится, это позволяет выкинуть поиск целиком — а поиск это 80% операций. GCC так делает в C++ по умолчанию (`-ffinite-loops`, начиная с C++11), Clang — и в C, и в C++.

Сумма всегда 0: случайный ключ из 24 символов практически не совпадает ни с одним ключом в дереве (вариантов 62²⁴), так что поиск ничего не находит. Но компилятор знать этого не может и обязан искать.

Проверка на ноутбуке с i7-4810MQ (GCC 13, Clang 18), медиана, с:

| Вариант | Результат отбрасывается | Результат используется |
|---|---|---|
| C++, g++ | 1.93 | 3.24 |
| C++, clang++ | 2.00 | 3.58 |
| C, gcc | 4.12 | 4.10 |
| C, gcc `-ffinite-loops` | 2.55 | — |
| C, clang | 2.58 | 4.12 |

Отсюда и «победа» C++ в старых замерах: без суммы он быстрее C в 2 раза, с суммой — на 20%. Когда поиск честный, gcc и clang на C одинаковы, а на C++ g++ быстрее clang++ на 10%. PGO (`-fprofile-use`) у g++ ничего не дал (1.94 против 1.95): в тесте почти всё время уходит на ожидание памяти.

## Замеры на Linux

Те же исходники, собранные под Linux. Каждый круг запускает все программы по очереди, кругов 7. В таблицах время в секундах: лучшее, худшее и медиана. Место — по медиане, размер — как собрано.

Все версии с контрольной суммой, все языки мерил одним заходом на каждой машине.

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
| 1 | NASM | 3.88 | 4.39 | 4.11 | 14 kB |
| 2 | Rust | 4.21 | 4.63 | 4.44 | 488 kB |
| 3 | Rattle | 4.19 | 4.80 | 4.61 | 232 kB |
| 4 | C++ | 4.52 | 5.04 | 4.77 | 22 kB |
| 5 | Go | 5.71 | 6.59 | 5.89 | 1 592 kB |
| 6 | FreePascal | 5.50 | 6.77 | 5.95 | 280 kB |
| 7 | C | 6.34 | 6.83 | 6.62 | 18 kB |
| 8 | Node | 8.15 | 9.53 | 8.60 | 2 kB |
| 9 | PyPy --jit | 9.52 | 10.63 | 10.30 | 2 kB |
| 10 | Bun | 10.67 | 11.69 | 11.16 | 2 kB |
| 11 | Python -OO | 15.99 | 19.07 | 16.87 | 2 kB |
| 12 | Python -O | 16.42 | 17.84 | 16.92 | 2 kB |

Первый заход на VPS испортил внешний шум: в трёх кругах из семи все языки разом стали медленнее на 20–35%. В таблице повторный заход: в нём круги в среднем медленнее лучших значений не больше чем на 9%, общих провалов нет.

### Ноутбук: Intel Core i7-4810MQ

- CPU: Intel Core i7-4810MQ (Haswell) 2.8–3.8 GHz, 4 ядра / 8 потоков
- RAM: DDR3L 16 GB
- OS: Linux Mint 22.3, ядро 7.0
- Рабочая ОС, не чистые замеры
- Те же версии, что на VPS; C и C++ собраны на этой машине

| # | Язык | Лучшее | Худшее | Медиана | Размер |
|---|---|---|---|---|---|
| 1 | Rattle | 2.75 | 2.85 | 2.80 | 232 kB |
| 2 | NASM | 2.80 | 2.90 | 2.83 | 14 kB |
| 3 | Rust | 2.99 | 3.08 | 3.06 | 488 kB |
| 4 | C++ | 3.20 | 3.35 | 3.23 | 22 kB |
| 5 | C | 4.04 | 4.58 | 4.09 | 18 kB |
| 6 | Go | 4.27 | 4.36 | 4.32 | 1 592 kB |
| 7 | FreePascal | 5.46 | 5.60 | 5.49 | 280 kB |
| 8 | Node | 7.35 | 7.75 | 7.53 | 2 kB |
| 9 | PyPy --jit | 7.51 | 7.65 | 7.57 | 2 kB |
| 10 | Bun | 7.52 | 7.66 | 7.60 | 2 kB |
| 11 | Python -O | 15.73 | 15.83 | 15.78 | 2 kB |
| 12 | Python -OO | 15.68 | 16.00 | 15.98 | 2 kB |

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
