// SPDX-License-Identifier: Apache-2.0
package main

import "testing"

func TestBalanced(t *testing.T) {
	slots := map[string][10]int{}
	for r := range 20 {
		seen := map[string]bool{}
		for k := range 10 {
			i := 10*r + k
			round, tool, mode := position(i)
			id := tool + "/" + mode
			_, other, control := position(10*(r^1) + 9 - k)
			if round != r+1 || seen[id] || tool != other || mode != control {
				t.Fatal(i, id)
			}
			seen[id] = true
			x := slots[id]
			x[k]++
			slots[id] = x
		}
	}
	for id, counts := range slots {
		for _, count := range counts {
			if count != 2 {
				t.Fatal(id, counts)
			}
		}
	}
}
