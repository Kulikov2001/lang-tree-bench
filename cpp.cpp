// tree_bench.cpp
// Компиляция в Visual Studio: Release x64, /O2 или /Ox, /GL (Link Time Optimization)
// Или в командной строке разработчика VS:
// cl /EHsc /O2 /GL /favor:INTEL_SSE42 tree_bench.cpp

#include <iostream>
#include <string>
#include <random>
#include <chrono>
#include <iomanip>
#include <vector>

constexpr size_t N_INITIAL = 1'200'000;
constexpr size_t N_OPERATIONS = 1'200'000;
constexpr size_t STR_LEN = 24;

struct Node {
    std::string key;
    uint64_t    value;
    Node* left = nullptr;
    Node* right = nullptr;

    Node(std::string k, uint64_t v) : key(std::move(k)), value(v) {}
};

std::string random_string(std::mt19937_64& rng) {
    static const char chars[] =
        "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
    static std::uniform_int_distribution<size_t> dist(0, sizeof(chars) - 2);

    std::string s;
    s.reserve(STR_LEN);
    for (size_t i = 0; i < STR_LEN; ++i) {
        s += chars[dist(rng)];
    }
    return s;
}

void insert_iterative(Node* root, std::string key, uint64_t value) {
    if (!root) return;

    Node* current = root;
    while (true) {
        if (key < current->key) {
            if (current->left) {
                current = current->left;
            }
            else {
                current->left = new Node(std::move(key), value);
                return;
            }
        }
        else if (key > current->key) {
            if (current->right) {
                current = current->right;
            }
            else {
                current->right = new Node(std::move(key), value);
                return;
            }
        }
        else {
            current->value = value;  // обновляем значение
            return;
        }
    }
}

uint64_t find_iterative(const Node* root, const std::string& key) {
    const Node* current = root;
    while (current) {
        if (key == current->key) return current->value;
        if (key < current->key) {
            current = current->left;
        }
        else {
            current = current->right;
        }
    }
    return 0;
}

void delete_tree(Node* node) {
    if (!node) return;
    delete_tree(node->left);
    delete_tree(node->right);
    delete node;
}

int main() {
    std::random_device rd;
    std::mt19937_64 rng(rd());

    auto t0 = std::chrono::steady_clock::now();

    std::cout << "Заполнение дерева ";
    std::cout.flush();

    Node* root = new Node(random_string(rng), 0);

    for (size_t i = 1; i <= N_INITIAL; ++i) {
        insert_iterative(root, random_string(rng), i);
        if (i % 100'000 == 0) {
            std::cout << ".";
            std::cout.flush();
        }
    }
    std::cout << "\n";

    std::cout << "Операции...\n";

    size_t ops = 0;
    uint64_t checksum = 0; // сумма результатов поиска: без неё компилятор вправе выкинуть поиск
    while (ops < N_OPERATIONS) {
        std::uniform_int_distribution<int> dist_r(0, 9);
        int r = dist_r(rng);
        std::string key = random_string(rng);

        if (r <= 4) {           // ~50% поиск
            checksum += find_iterative(root, key);
        }
        else if (r <= 6) {    // ~20% вставка
            insert_iterative(root, std::move(key), ops + 10'000'000);
        }
        else {                // ~30% поиск (имитация удаления)
            checksum += find_iterative(root, key);
        }
        ++ops;
    }

    auto dt = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();

    std::cout << "\nВремя: " << std::fixed << std::setprecision(2) << dt << " с\n";
    std::cout << "Операций в секунду: " << std::fixed << std::setprecision(0)
        << (static_cast<double>(N_OPERATIONS) / dt) << "\n";
    std::cout << "Контрольная сумма: " << checksum << "\n";

    delete_tree(root);

    std::cout << "\nНажмите Enter для выхода...";
    std::cin.get();

    return 0;
}