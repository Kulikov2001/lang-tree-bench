# Бенчмарк ЯП по дереву O(log n)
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

Мое железо: 
- OS: Windows 10 x64 22H2
- CPU: Intel Core i7-4870MQ (Haswell) 4 core +HyperThreading +Virtualization -SpeedStep
- RAM: DDR3L 16gb
- SSD
- Рабочая ОС, не чистые замеры

Мои результаты:
N) Lang (Best/Worst [sec], kB)
1) C++ 	      (2.88/3.27, 21kB)
2) NASM       (3.72/4.28, 62kB)
3) Rust       (4.38/4.49, 180kB)
4) Go 	      (5.03/5.76, 1 589 kB)
5) C 	      (5.26/5.59, 63kB)
6) FreePascal (5.89/6.48, 92kB)
7) Bun 	      (8.8/8.97, 3kB)
8) PyPy --jit (9.04,9.69, 3kB)
9) Node       (9.21/9.26, 3kB) (флаги не повлияли на тест, кроме `--optimize-for-size` — негативно, ~+3.5сек)
10) Python -O  (19.07/19.07, 3kB)
11) Python -OO (19.94/23.84. 3kB)
