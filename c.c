#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <stdint.h>  // Добавлено для uint64_t

#define N_INITIAL     1200000
#define N_OPERATIONS  1200000
#define STR_LEN       24

typedef struct Node {
    char* key;
    uint64_t value;
    struct Node* left;
    struct Node* right;
} Node;

// Прототипы функций
char* random_string(void);
void insert_iterative(Node* root, char* key, uint64_t value);
uint64_t find_iterative(const Node* root, const char* key);
void delete_tree(Node* node);

// Генерация случайной строки
char* random_string(void) {
    static const char chars[] = 
        "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
    
    char* s = (char*)malloc((STR_LEN + 1) * sizeof(char));
    if (!s) return NULL;
    
    for (size_t i = 0; i < STR_LEN; ++i) {
        s[i] = chars[rand() % (sizeof(chars) - 1)];
    }
    s[STR_LEN] = '\0';
    return s;
}

// Итеративная вставка
void insert_iterative(Node* root, char* key, uint64_t value) {
    if (!root) return;
    
    Node* current = root;
    while (1) {
        int cmp = strcmp(key, current->key);
        if (cmp < 0) {
            if (current->left) {
                current = current->left;
            } else {
                current->left = (Node*)malloc(sizeof(Node));
                current->left->key = key;
                current->left->value = value;
                current->left->left = NULL;
                current->left->right = NULL;
                return;
            }
        } else if (cmp > 0) {
            if (current->right) {
                current = current->right;
            } else {
                current->right = (Node*)malloc(sizeof(Node));
                current->right->key = key;
                current->right->value = value;
                current->right->left = NULL;
                current->right->right = NULL;
                return;
            }
        } else {
            // Обновление значения
            current->value = value;
            free(key); // Ключ не нужен, освобождаем
            return;
        }
    }
}

// Итеративный поиск
uint64_t find_iterative(const Node* root, const char* key) {
    const Node* current = root;
    while (current) {
        int cmp = strcmp(key, current->key);
        if (cmp == 0) return current->value;
        if (cmp < 0) {
            current = current->left;
        } else {
            current = current->right;
        }
    }
    return 0;
}

// Удаление дерева
void delete_tree(Node* node) {
    if (!node) return;
    delete_tree(node->left);
    delete_tree(node->right);
    free(node->key);
    free(node);
}

int main(void) {
    clock_t t0 = clock();
    srand((unsigned int)time(NULL));
    
    printf("Заполнение дерева ");
    
    // Создаем корень
    Node* root = (Node*)malloc(sizeof(Node));
    if (!root) {
        perror("Ошибка выделения памяти для корня");
        return 1;
    }
    
    root->key = random_string();
    if (!root->key) {
        perror("Ошибка выделения памяти для ключа корня");
        free(root);
        return 1;
    }
    
    root->value = 0;
    root->left = NULL;
    root->right = NULL;
    
    // Заполняем дерево
    for (size_t i = 1; i <= N_INITIAL; ++i) {
        char* key = random_string();
        if (!key) {
            printf("\nОшибка выделения памяти для ключа на итерации %zu\n", i);
            break;
        }
        insert_iterative(root, key, i);
        
        if (i % 100000 == 0) {
            printf(".");
            fflush(stdout);
        }
    }
    printf("\n");
    
    printf("Операции...\n");
    
    size_t ops = 0;
    uint64_t checksum = 0; // сумма результатов поиска: без неё компилятор вправе выкинуть поиск
    while (ops < N_OPERATIONS) {
        int r = rand() % 10;
        char* key = random_string();
        if (!key) {
            printf("\nОшибка выделения памяти для ключа операции %zu\n", ops);
            break;
        }
        
        if (r <= 4) {           // ~50% поиск
            checksum += find_iterative(root, key);
            free(key);
        } else if (r <= 6) {    // ~20% вставка
            insert_iterative(root, key, ops + 10000000);
        } else {                // ~30% поиск (имитация удаления)
            checksum += find_iterative(root, key);
            free(key);
        }
        ++ops;
    }
    
    double dt = (double)(clock() - t0) / CLOCKS_PER_SEC;
    
    printf("\nВремя: %.2f с\n", dt);
    printf("Операций в секунду: %.0f\n", (double)N_OPERATIONS / dt);
    printf("Контрольная сумма: %llu\n", (unsigned long long)checksum);
    
    delete_tree(root);
    return 0;
}