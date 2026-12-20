// tree_bench.js

const N_INITIAL = 1_200_000;
const N_OPERATIONS = 1_200_000;
const STR_LEN = 24;

class Node {
  constructor(key, value) {
    this.key = key;
    this.value = value;
    this.left = null;
    this.right = null;
  }
}

function randomString() {
  const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
  let result = '';
  for (let i = 0; i < STR_LEN; i++) {
    result += chars.charAt(Math.floor(Math.random() * chars.length));
  }
  return result;
}

function insertIterative(root, key, value) {
  if (!root) return;

  let current = root;
  while (true) {
    if (key < current.key) {
      if (current.left) {
        current = current.left;
      } else {
        current.left = new Node(key, value);
        return;
      }
    } else if (key > current.key) {
      if (current.right) {
        current = current.right;
      } else {
        current.right = new Node(key, value);
        return;
      }
    } else {
      // ключ уже есть → обновляем значение
      current.value = value;
      return;
    }
  }
}

function findIterative(root, key) {
  let current = root;
  while (current) {
    if (key === current.key) return current.value;
    if (key < current.key) {
      current = current.left;
    } else {
      current = current.right;
    }
  }
  return null;
}

function main() {
  const t0 = performance.now();

  const root = new Node(randomString(), 0);

  process.stdout.write('Заполнение дерева ');
  for (let i = 1; i <= N_INITIAL; i++) {
    insertIterative(root, randomString(), i);
    if (i % 100_000 === 0) {
      process.stdout.write('.');
    }
  }
  console.log();

  console.log('Операции...');

  let ops = 0;
  let checksum = 0; // сумма результатов поиска: без неё движок вправе выкинуть поиск
  while (ops < N_OPERATIONS) {
    const r = Math.floor(Math.random() * 10);
    const key = randomString();

    if (r <= 4) {          // ~50% поиск
      checksum += findIterative(root, key) ?? 0;
    } else if (r <= 6) {    // ~20% вставка
      insertIterative(root, key, ops + 10_000_000);
    } else {                // ~30% поиск (имитация удаления / проверки)
      checksum += findIterative(root, key) ?? 0;
    }

    ops++;
  }

  const dt = (performance.now() - t0) / 1000;
  console.log(`\nВремя: ${dt.toFixed(2)} с`);
  console.log(`Операций в секунду: ${(N_OPERATIONS / dt).toLocaleString('ru-RU', { maximumFractionDigits: 0 })}`);
  console.log(`Контрольная сумма: ${checksum}`);
}

main();