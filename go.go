// tree_bench.go

package main

import (
	"fmt"
	"math/rand"
	"os"
	"strings"
	"time"
)

const (
	NInitial    = 1_200_000
	NOperations = 1_200_000
	StrLen      = 24
)

type Node struct {
	Key   string
	Value uint64
	Left  *Node
	Right *Node
}

func randomString() string {
	const chars = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
	var sb strings.Builder
	sb.Grow(StrLen)
	for i := 0; i < StrLen; i++ {
		sb.WriteByte(chars[rand.Intn(len(chars))])
	}
	return sb.String()
}

func insertIterative(root *Node, key string, value uint64) {
	if root == nil {
		return
	}

	current := root
	for {
		if key < current.Key {
			if current.Left != nil {
				current = current.Left
			} else {
				current.Left = &Node{Key: key, Value: value}
				return
			}
		} else if key > current.Key {
			if current.Right != nil {
				current = current.Right
			} else {
				current.Right = &Node{Key: key, Value: value}
				return
			}
		} else {
			// ключ уже есть → обновляем
			current.Value = value
			return
		}
	}
}

func findIterative(root *Node, key string) uint64 {
	current := root
	for current != nil {
		if key == current.Key {
			return current.Value
		}
		if key < current.Key {
			current = current.Left
		} else {
			current = current.Right
		}
	}
	return 0
}

func main() {
	rand.Seed(time.Now().UnixNano())

	t0 := time.Now()

	root := &Node{Key: randomString(), Value: 0}

	fmt.Fprint(os.Stdout, "Заполнение дерева ")
	for i := uint64(1); i <= NInitial; i++ {
		insertIterative(root, randomString(), i)
		if i%100_000 == 0 {
			fmt.Fprint(os.Stdout, ".")
			os.Stdout.Sync()
		}
	}
	fmt.Println()

	fmt.Println("Операции...")

	var ops uint64
	var checksum uint64 // сумма результатов поиска: без неё компилятор вправе выкинуть поиск
	for ops < NOperations {
		r := rand.Intn(10)
		key := randomString()

		switch {
		case r <= 4: // ~50% поиск
			checksum += findIterative(root, key)
		case r <= 6: // ~20% вставка
			insertIterative(root, key, ops+10_000_000)
		default: // ~30% поиск (имитация удаления)
			checksum += findIterative(root, key)
		}
		ops++
	}

	dt := time.Since(t0).Seconds()
	fmt.Printf("\nВремя: %.2f с\n", dt)
	fmt.Printf("Операций в секунду: %.0f\n", float64(NOperations)/dt)
	fmt.Printf("Контрольная сумма: %d\n", checksum)
}