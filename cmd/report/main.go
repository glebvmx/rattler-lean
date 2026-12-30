// SPDX-License-Identifier: Apache-2.0
// Command report derives all timing tables and figures from samples.jsonl.
package main

import (
	"bufio"
	"bytes"
	"encoding/csv"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"log"
	"math"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/glebvmx/rattler-lean/cmd/internal/run"
)

type row struct {
	run.Sample
	wall, user, sys, rss int64
}

func readSamples(r io.Reader) ([]row, error) {
	sc := bufio.NewScanner(r)
	var rows []row
	lengths := map[string]int{}
	for sc.Scan() {
		i := len(rows)
		var s run.Sample
		dec := json.NewDecoder(bytes.NewReader(sc.Bytes()))
		dec.DisallowUnknownFields()
		if err := dec.Decode(&s); err != nil {
			return nil, fmt.Errorf("sample %d: %w", i+1, err)
		}
		if dec.Decode(new(any)) != io.EOF || s.Status != "ok" || s.Started.IsZero() || !run.SHA.MatchString(s.SourceSHA) {
			return nil, fmt.Errorf("sample %d is malformed or failed (%s)", i+1, s.Status)
		}
		round, tool, mode := run.Position(i)
		if s.Round != round || s.Tool != tool || s.Mode != mode || s.Round > s.Rounds ||
			(i > 0 && (s.SourceSHA != rows[0].SourceSHA || s.Rounds != rows[0].Rounds)) {
			return nil, fmt.Errorf("inconsistent series at sample %d, expected %d/%s/%s", i+1, round, tool, mode)
		}
		key := tool + "/" + mode
		if n := len(s.Steps); n < 1 || n > 2 || (lengths[key] != 0 && lengths[key] != n) {
			return nil, fmt.Errorf("invalid step count at sample %d", i+1)
		}
		lengths[key] = len(s.Steps)
		x := row{Sample: s}
		for _, p := range s.Steps {
			if p.Wall <= 0 || p.User < 0 || p.Sys < 0 || p.RSS <= 0 || p.Exit != 0 ||
				p.Wall > math.MaxInt64-x.wall || p.User > math.MaxInt64-x.user-x.sys ||
				p.Sys > math.MaxInt64-x.user-x.sys-p.User {
				return nil, fmt.Errorf("invalid timed process at sample %d", i+1)
			}
			x.wall += p.Wall
			x.user += p.User
			x.sys += p.Sys
			x.rss = max(x.rss, p.RSS)
		}
		rows = append(rows, x)
	}
	if err := sc.Err(); err != nil {
		return nil, err
	}
	if len(rows) == 0 || len(rows)%run.PerRound != 0 || len(rows)/run.PerRound != rows[0].Rounds {
		return nil, errors.New("incomplete run")
	}
	return rows, nil
}

func csvData(rows []row) []byte {
	var b bytes.Buffer
	w := csv.NewWriter(&b)
	w.Write(strings.Split("source_sha,started_utc,round,tool,mode,steps,wall_ns,user_ns,sys_ns,cpu_ns,peak_rss_kib", ","))
	num := func(v int64) string { return strconv.FormatInt(v, 10) }
	for _, r := range rows {
		w.Write([]string{r.SourceSHA, r.Started.UTC().Format(time.RFC3339Nano),
			strconv.Itoa(r.Round), r.Tool, r.Mode, strconv.Itoa(len(r.Steps)),
			num(r.wall), num(r.user), num(r.sys), num(r.user + r.sys), num(r.rss)})
	}
	w.Flush()
	return b.Bytes()
}

type stats struct {
	min, median, p95, max float64
}

func describe(xs []float64) stats {
	slices.Sort(xs)
	n := len(xs)
	return stats{xs[0], (xs[(n-1)/2] + xs[n/2]) / 2, xs[n-1-n/20], xs[n-1]}
}

type metric struct {
	file, name, unit string
	value            func(row) float64
}

var metrics = []metric{
	{"wall", "Wall time", "ms", func(r row) float64 { return float64(r.wall) / 1e6 }},
	{"cpu", "CPU time", "ms", func(r row) float64 { return float64(r.user+r.sys) / 1e6 }},
	{"rss", "Peak RSS", "MiB", func(r row) float64 { return float64(r.rss) / 1024 }},
}

type group struct {
	mode, tool string
	stats
}

func summarize(rows []row, m metric) []group {
	var groups []group
	for _, mode := range run.Modes {
		for _, tool := range run.Tools {
			var xs []float64
			for _, r := range rows {
				if r.Mode == mode && r.Tool == tool {
					xs = append(xs, m.value(r))
				}
			}
			groups = append(groups, group{mode, tool, describe(xs)})
		}
	}
	return groups
}

func outputs(rows []row) map[string][]byte {
	files := map[string][]byte{"samples.csv": csvData(rows)}
	var md strings.Builder
	n := rows[0].Rounds
	fmt.Fprintf(&md, "# STP verification measurements\n\nSource `%s` · %d samples per tool and mode.\n\n", rows[0].SourceSHA, n)
	if n < 10 {
		md.WriteString("**Smoke run only.** Fewer than ten samples per tool and mode.\n\n")
	}
	md.WriteString("The median averages the middle pair for even sample counts. The p95 is the nearest rank at or above 95%. " +
		"Each sample sums elapsed time and CPU time (user plus system) across sequential commands and takes their largest peak RSS. " +
		"Cached rows measure reuse. See [the raw records](samples.jsonl) and [the per-sample totals](samples.csv).\n")
	for _, m := range metrics {
		groups := summarize(rows, m)
		fmt.Fprintf(&md, "\n## %s (%s)\n\n![%s](%s.svg)\n\n", m.name, m.unit, m.name, m.file)
		md.WriteString("| Mode | Tool | Min | Median | p95 | Max |\n|---|---|---:|---:|---:|---:|\n")
		for _, g := range groups {
			fmt.Fprintf(&md, "| %s | %s | %.3f | %.3f | %.3f | %.3f |\n",
				g.mode, label[g.tool], g.min, g.median, g.p95, g.max)
		}
		files[m.file+".svg"] = chart(m, groups, n)
	}
	files["summary.md"] = []byte(md.String())
	return files
}

func generate(dir string) error {
	f, err := os.Open(filepath.Join(dir, "samples.jsonl"))
	if err != nil {
		return err
	}
	defer f.Close()
	rows, err := readSamples(f)
	if err != nil {
		return err
	}
	for name, data := range outputs(rows) {
		if err := os.WriteFile(filepath.Join(dir, name), data, 0644); err != nil {
			return err
		}
	}
	return nil
}

func main() {
	dir := flag.String("dir", "results/run", "directory containing samples.jsonl")
	flag.Parse()
	if err := generate(*dir); err != nil {
		log.Fatal(err)
	}
}
