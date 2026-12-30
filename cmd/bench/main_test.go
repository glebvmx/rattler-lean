// SPDX-License-Identifier: Apache-2.0
package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/glebvmx/rattler-lean/cmd/internal/run"
)

func TestLoad(t *testing.T) {
	t.Setenv("STP_TEST_DIR", "a b")
	const item = `{"dir":"$STP_TEST_DIR","cold":[["lean","a b"],["foo"]],"warm":[["x"]],"cached":[["z"]]}`
	data := `{"lean":` + item + `,"antt":` + item + `}`
	cfg, err := load([]byte(data))
	if err != nil || cfg["lean"].Dir != "a b" || cfg["antt"].Cold[0][1] != "a b" {
		t.Fatal(cfg, err)
	}
	for _, bad := range []string{"{}", data + "{}", strings.Replace(data, `[["z"]]`, "[]", 1)} {
		if _, err := load([]byte(bad)); err == nil {
			t.Fatal("accepted bad config", bad)
		}
	}
}

func TestFailedRunPersists(t *testing.T) {
	for _, stage := range []string{"command", "prepare", "verify"} {
		dir := t.TempDir()
		hook := filepath.Join(dir, "hook.sh")
		if err := os.WriteFile(hook, []byte("test \"$1\" != "+stage+"\n"), 0600); err != nil {
			t.Fatal(err)
		}
		prog := "true"
		if stage == "command" {
			prog = "false"
		}
		cfg := map[string]recipe{"lean": {Dir: dir, Cold: [][]string{{prog}}}}
		for i := 0; i < 2; i++ {
			if err := collect(cfg, hook, dir, strings.Repeat("a", 40), 1); err == nil || (i == 1 && !os.IsExist(err)) {
				t.Fatalf("unexpected result for %s attempt %d: %v", stage, i, err)
			}
		}
		b, err := os.ReadFile(filepath.Join(dir, "samples.jsonl"))
		if err != nil {
			t.Fatal(err)
		}
		var s run.Sample
		if err := json.Unmarshal(b, &s); err != nil || s.Status != stage+"_failed" {
			t.Fatal(s, err)
		}
		if stage == "command" && s.Steps[0].Exit != 1 {
			t.Fatal("missing exit code")
		}
	}
}
