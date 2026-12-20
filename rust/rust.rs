use rand::Rng;
use rand::distributions::Alphanumeric;
use std::time::Instant;
use std::collections::BTreeMap;

const N_INITIAL: usize = 1_200_000;
const N_OPERATIONS: usize = 1_200_000;
const STRING_LEN: usize = 24;

fn random_string() -> String {
    rand::thread_rng()
        .sample_iter(&Alphanumeric)
        .take(STRING_LEN)
        .map(char::from)
        .collect()
}

struct Node {
    key: String,
    value: u64,
    left: Option<Box<Node>>,
    right: Option<Box<Node>>,
}

impl Node {
    fn new(key: String, value: u64) -> Self {
        Node { key, value, left: None, right: None }
    }

    fn insert(&mut self, key: String, value: u64) {
        if key < self.key {
            if let Some(ref mut left) = self.left {
                left.insert(key, value);
            } else {
                self.left = Some(Box::new(Node::new(key, value)));
            }
        } else if key > self.key {
            if let Some(ref mut right) = self.right {
                right.insert(key, value);
            } else {
                self.right = Some(Box::new(Node::new(key, value)));
            }
        }
    }

    fn find(&self, key: &str) -> Option<u64> {
        if key == self.key {
            Some(self.value)
        } else if key < self.key {
            self.left.as_ref().and_then(|n| n.find(key))
        } else {
            self.right.as_ref().and_then(|n| n.find(key))
        }
    }
}

fn main() {
    let start = Instant::now();

    let mut rng = rand::thread_rng();
    let mut root = Node::new(random_string(), 0);

    // начальная вставка
    for i in 1..N_INITIAL {
        root.insert(random_string(), i as u64);
        if i % 100_000 == 0 {
            print!(".");
        }
    }
    println!();

    // операции
    let mut keys_for_delete: Vec<String> = Vec::with_capacity(N_OPERATIONS / 6);
    let mut ops_count = 0;
    let mut checksum: u64 = 0; // сумма результатов поиска: без неё компилятор вправе выкинуть поиск

    while ops_count < N_OPERATIONS {
        let r: u32 = rng.gen_range(0..10);
        let key = random_string();

        match r {
            0..=4 => { // поиск ~50%
                checksum = checksum.wrapping_add(root.find(&key).unwrap_or(0));
            }
            5..=6 => { // вставка ~20%
                root.insert(key, ops_count as u64);
            }
            7..=9 => { // удаление — имитируем через поиск и пропуск (настоящее удаление сложнее)
                // для упрощения просто ищем — это тоже нагрузка на рекурсию
                checksum = checksum.wrapping_add(root.find(&key).unwrap_or(0));
                if ops_count % 3 == 0 {
                    keys_for_delete.push(key);
                }
            }
            _ => {}
        }
        ops_count += 1;
    }

    let duration = start.elapsed();

    println!("Дерево построено + {} операций", N_OPERATIONS);
    println!("Время: {:.2} с", duration.as_secs_f64());
    println!("Контрольная сумма: {}", checksum);
}