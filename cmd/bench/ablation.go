// SPDX-License-Identifier: Apache-2.0
package main

import (
	"os"
	"path/filepath"

	"github.com/glebvmx/rattler-lean/cmd/internal/run"
)

var conditions = [...]struct{ tool, mode string }{
	{"release", "proof"}, {"core", "imports"}, {"antt", "proof"},
	{"matched", "imports"}, {"init", "imports"}, {"matched", "proof"},
	{"release", "imports"}, {"omega", "imports"}, {"core", "proof"}, {"antt", "imports"},
}

// Reverse each pair and rotate between pairs. Over 20 rounds each condition
// occupies each slot twice and precedes every other condition ten times.
func position(i int) (int, string, string) {
	const width = len(conditions)
	round, slot := i/width, i%width
	if round%2 == 1 {
		slot = width - 1 - slot
	}
	c := conditions[(slot+round/2)%width]
	return round + 1, c.tool, c.mode
}

func experiment(s run.Sample) recipe {
	dir := filepath.Join(os.Getenv("RUN"), s.Tool+"-"+s.Mode)
	if s.Tool == "antt" {
		return recipe{Dir: dir, direct: []string{"antt", "check", "-j", "1", "src"}}
	}
	path := dir
	if s.Tool == "release" || s.Tool == "matched" {
		path += ":" + os.Getenv("MATHLIB_PATH")
	}
	return recipe{Dir: dir, env: []string{"LEAN_PATH=" + path},
		direct: []string{"lean", "-j1", "-o", "STP/Proof.olean", "STP/Proof.lean"}}
}
