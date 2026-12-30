// SPDX-License-Identifier: Apache-2.0
package main

import (
	"bytes"
	"encoding/csv"
	"encoding/json"
	"encoding/xml"
	"strings"
	"testing"
	"time"

	"github.com/glebvmx/rattler-lean/cmd/internal/run"
)

func TestStatistics(t *testing.T) {
	var x, y series
	for i := range x {
		x[i] = float64(20 - i)
		y[i] = x[i]
		if i < 6 {
			y[i] += 10
		} else if i < 12 {
			y[i] -= 6
		}
	}
	if x.median() != 10.5 || x.percentile(95) != 19 || x.percentile(25) != 5 || x.percentile(75) != 15 {
		t.Fatal("wrong ranks")
	}
	if x.sub(y).median() != 0 || x.median()-y.median() == 0 {
		t.Fatal("round pairing lost")
	}
	if got := shares(4, 3, 2, 1); got != [3]string{"33.33%", "33.34%", "33.33%"} {
		t.Fatal(got)
	}
	if got := shares(4, 5, 2, 3); got != [3]string{"-100.00%", "300.00%", "-100.00%"} {
		t.Fatal(got)
	}
	if shares(1, 2, 3, 1)[0] != "n/a" || percent(0, 0) != "n/a" {
		t.Fatal("zero denominator")
	}
}

func fixture(t *testing.T) string {
	var buf bytes.Buffer
	for j := 1; j <= rounds; j++ {
		for k := range names {
			i := (k + j) % len(names)
			tool, mode, _ := strings.Cut(names[i], "/")
			s := run.Sample{SourceSHA: strings.Repeat("a", 40), Round: j, Rounds: rounds, Tool: tool, Mode: mode, Started: time.Unix(int64(j), 0).UTC(), Status: "ok",
				Steps: []run.Step{{Wall: int64(20-i) * 1000000, User: 700000, Sys: 300000, RSS: 4096}}}
			if err := json.NewEncoder(&buf).Encode(s); err != nil {
				t.Fatal(err)
			}
		}
	}
	return buf.String()
}

func TestReport(t *testing.T) {
	data := fixture(t)
	rows, err := read(strings.NewReader(data))
	if err != nil {
		t.Fatal(err)
	}
	out := report(rows)
	if !bytes.Contains(out["summary.md"], []byte("B0−C0 is **100.00%** of B−C")) {
		t.Fatal("wrong import coverage")
	}
	if err := xml.Unmarshal(out["ablation.svg"], new(struct{})); err != nil {
		t.Fatal(err)
	}
	records, err := csv.NewReader(bytes.NewReader(out["samples.csv"])).ReadAll()
	if err != nil || len(records) != 201 || records[1][8] != "1000000" {
		t.Fatal("unexpected CPU totals", err)
	}
	_, tail, _ := strings.Cut(data, "\n")
	duplicate, _, _ := strings.Cut(tail, "\n")
	for name, bad := range map[string]string{
		"missing":       tail,
		"duplicate":     duplicate + "\n" + tail,
		"mixed SHA":     strings.Replace(data, strings.Repeat("a", 40), strings.Repeat("b", 40), 1),
		"unknown tool":  strings.Replace(data, `"matched"`, `"fake"`, 1),
		"failed":        strings.Replace(data, `"ok"`, `"failed"`, 1),
		"invalid round": strings.Replace(data, `"round":1,`, `"round":0,`, 1),
		"bad exit":      strings.Replace(data, `"exit_code":0`, `"exit_code":1`, 1),
		"extra step":    strings.Replace(data, `"steps":[`, `"steps":[{"wall_ns":1,"user_ns":0,"sys_ns":0,"peak_rss_kib":1,"exit_code":0},`, 1),
	} {
		if _, err := read(strings.NewReader(bad)); err == nil {
			t.Error("accepted", name)
		}
	}
}
