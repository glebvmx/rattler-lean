// SPDX-License-Identifier: Apache-2.0
package main

import (
	"bytes"
	"encoding/csv"
	"encoding/json"
	"encoding/xml"
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/glebvmx/rattler-lean/cmd/internal/run"
)

func TestQuantiles(t *testing.T) {
	xs := make([]float64, 20)
	for i := range xs {
		xs[i] = float64(len(xs) - i)
	}
	if got := describe(xs); got != (stats{1, 10.5, 19, 20}) {
		t.Fatal(got)
	}
	if got := describe([]float64{9, 2, 3}); got != (stats{2, 3, 9, 9}) {
		t.Fatal(got)
	}
}

func fixture(t *testing.T) []byte {
	t.Helper()
	var buf bytes.Buffer
	for i := 0; i < 2*run.PerRound; i++ {
		s := run.Sample{
			SourceSHA: strings.Repeat("a", 40),
			Started:   time.Unix(int64(i), 0).UTC(),
			Status:    "ok",
			Rounds:    2,
			Steps: []run.Step{
				{Wall: 4000000, User: 800000, Sys: 100000, RSS: 4096},
				{Wall: 1000000, User: 200000, Sys: 300000, RSS: 2048},
			},
		}
		s.Round, s.Tool, s.Mode = run.Position(i)
		if err := json.NewEncoder(&buf).Encode(s); err != nil {
			t.Fatal(err)
		}
	}
	return buf.Bytes()
}

func TestReport(t *testing.T) {
	rows, err := readSamples(bytes.NewReader(fixture(t)))
	if err != nil {
		t.Fatal(err)
	}
	if rows[0].Tool != "lean" || rows[1].Tool != "antt" || rows[6].Tool != "antt" || rows[7].Tool != "lean" {
		t.Fatal("tools must alternate between rounds")
	}
	files := outputs(rows)
	if !reflect.DeepEqual(files, outputs(rows)) {
		t.Fatal("report must be deterministic")
	}
	records, err := csv.NewReader(bytes.NewReader(files["samples.csv"])).ReadAll()
	if err != nil || len(records) != 13 || strings.Join(records[1][6:], ",") != "5000000,1000000,400000,1400000,4096" {
		t.Fatalf("unexpected CSV totals: %v %v", records, err)
	}
	if !strings.Contains(string(files["summary.md"]), "Smoke run only") {
		t.Fatal("small series must be labeled")
	}
	for _, name := range []string{"wall.svg", "cpu.svg", "rss.svg"} {
		if err := xml.Unmarshal(files[name], new(struct{})); err != nil {
			t.Fatal(name, err)
		}
	}
}

func TestRejectBadSeries(t *testing.T) {
	data := string(fixture(t))
	lines := strings.SplitAfter(data, "\n")
	for name, bad := range map[string]string{
		"missing round": strings.Join(lines[:6], ""),
		"duplicate":     lines[0] + data,
		"bad SHA":       strings.Replace(data, strings.Repeat("a", 40), strings.Repeat("b", 40), 1),
		"failed hook":   strings.Replace(data, `"ok"`, `"verify_failed"`, 1),
		"command exit":  strings.Replace(data, `"exit_code":0`, `"exit_code":1`, 1),
		"missing CPU":   strings.Replace(data, `"sys_ns":100000,`, "", 1),
		"negative":      strings.Replace(data, `"wall_ns":4000000`, `"wall_ns":-1`, 1),
		"trailing JSON": data + "{}\n",
	} {
		if _, err := readSamples(strings.NewReader(bad)); err == nil {
			t.Error(name, "accepted")
		}
	}
}
