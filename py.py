# tree_bench.py
import time
import random
import string

N_INITIAL    = 1_200_000
N_OPERATIONS = 1_200_000
STR_LEN      = 24


class Node:
    __slots__ = ('key', 'value', 'left', 'right')

    def __init__(self, key: str, value: int):
        self.key = key
        self.value = value
        self.left = None
        self.right = None


def random_string() -> str:
    return ''.join(random.choices(string.ascii_letters + string.digits, k=STR_LEN))


def insert_iterative(root: Node, key: str, value: int) -> None:
    if not root:
        return

    current = root
    while True:
        if key < current.key:
            if current.left:
                current = current.left
            else:
                current.left = Node(key, value)
                return
        elif key > current.key:
            if current.right:
                current = current.right
            else:
                current.right = Node(key, value)
                return
        else:
            # ключ уже есть → можно обновить значение или пропустить
            current.value = value
            return


def find_iterative(root: Node, key: str) -> int | None:
    current = root
    while current:
        if key == current.key:
            return current.value
        elif key < current.key:
            current = current.left
        else:
            current = current.right
    return None


def main():
    t0 = time.perf_counter()

    # создаём корень
    root = Node(random_string(), 0)

    print("Заполнение дерева", end="", flush=True)
    for i in range(1, N_INITIAL + 1):
        insert_iterative(root, random_string(), i)
        if i % 100_000 == 0:
            print(".", end="", flush=True)
    print()

    print("Операции...", flush=True)

    ops = 0
    checksum = 0  # сумма результатов поиска
    while ops < N_OPERATIONS:
        r = random.randint(0, 9)
        key = random_string()

        if r <= 4:          # ~50% поиск
            checksum += find_iterative(root, key) or 0
        elif r <= 6:        # ~20% вставка
            insert_iterative(root, key, ops + 10_000_000)
        else:               # ~30% поиск (имитация удаления / проверки)
            checksum += find_iterative(root, key) or 0

        ops += 1

    dt = time.perf_counter() - t0
    print(f"\nВремя: {dt:.2f} с")
    print(f"Операций в секунду: {N_OPERATIONS / dt:,.0f}")
    print(f"Контрольная сумма: {checksum}")


if __name__ == "__main__":
    main()