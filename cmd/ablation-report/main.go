// SPDX-License-Identifier: Apache-2.0
// Command ablation-report compares matched runs by round.
package main

import (
	"bufio"
	"bytes"
	"encoding/csv"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"log"
	"math"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"time"

	"github.com/glebvmx/rattler-lean/cmd/internal/run"
)

const rounds = 20

var names = []string{
	"release/proof", "matched/proof", "core/proof", "antt/proof",
	"release/imports", "matched/imports", "core/imports", "antt/imports",
	"init/imports", "omega/imports",
}
var labels = []string{"A", "B", "C", "D", "A0", "B0", "C0", "D0", "Init", "Omega"}

func read(r io.Reader) ([]run.Sample, error) {
	var rows []run.Sample
	seen := map[[2]int]bool{}
	sc := bufio.NewScanner(r)
	for sc.Scan() {
		var s run.Sample
		d := json.NewDecoder(bytes.NewReader(sc.Bytes()))
		d.DisallowUnknownFields()
		if err := d.Decode(&s); err != nil {
			return nil, fmt.Errorf("line %d: %w", len(rows)+1, err)
		}
		i := slices.Index(names, s.Tool+"/"+s.Mode)
		key := [2]int{i, s.Round}
		if d.Decode(new(any)) != io.EOF || i < 0 || seen[key] || s.Rounds != rounds ||
			s.Round < 1 || s.Round > rounds || !run.SHA.MatchString(s.SourceSHA) ||
			len(rows) > 0 && s.SourceSHA != rows[0].SourceSHA || s.Started.IsZero() ||
			s.Status != "ok" || len(s.Steps) != 1 {
			return nil, fmt.Errorf("invalid or duplicate sample at line %d", len(rows)+1)
		}
		p := s.Steps[0]
		if p.Exit != 0 || p.Wall <= 0 || p.RSS <= 0 || p.User < 0 || p.Sys < 0 || p.User > math.MaxInt64-p.Sys {
			return nil, fmt.Errorf("invalid process statistics at line %d", len(rows)+1)
		}
		seen[key] = true
		rows = append(rows, s)
	}
	if err := sc.Err(); err != nil {
		return nil, err
	}
	if len(rows) != rounds*len(names) {
		return nil, fmt.Errorf("incomplete run with %d samples", len(rows))
	}
	return rows, nil
}

type series [rounds]float64

func (a series) sub(b series) series {
	for i := range a {
		a[i] -= b[i]
	}
	return a
}

// Sort by value on a copy. Pairing always uses the original round index.
func (a series) median() float64 {
	slices.Sort(a[:])
	return (a[9] + a[10]) / 2
}

func (a series) percentile(p int) float64 {
	slices.Sort(a[:])
	return a[(p*rounds+99)/100-1]
}

func percent(n, d float64) string {
	if d == 0 {
		return "n/a"
	}
	return fmt.Sprintf("%.2f%%", 100*n/d)
}

// Round cumulative shares so the displayed contributions sum to exactly 100%.
func shares(a, b, c, d float64) [3]string {
	if a == d {
		return [3]string{"n/a", "n/a", "n/a"}
	}
	x := math.Round(10000 * (a - b) / (a - d))
	y := math.Round(10000 * (a - c) / (a - d))
	f := func(n float64) string { return fmt.Sprintf("%.2f%%", n/100) }
	return [3]string{f(x), f(y - x), f(10000 - y)}
}

func contrasts(out io.Writer, unit string, v []series) {
	a, b, c, d := v[0].median(), v[1].median(), v[2].median(), v[3].median()
	part := shares(a, b, c, d)
	fmt.Fprintf(out, "\n### %s\n\n", unit)
	fmt.Fprintln(out, "| Contrast | Difference of medians | Share of A−D | Paired median | Paired Q1 to Q3 |")
	fmt.Fprintln(out, "|---|---:|---:|---:|---:|")
	show := func(name string, delta float64, share string, paired series) {
		fmt.Fprintf(out, "| %s | %.3f | %s | %.3f | %.3f to %.3f |\n", name, delta, share, paired.median(), paired.percentile(25), paired.percentile(75))
	}
	for i, name := range []string{"A−B · Proof adaptation", "B−C · Mathlib with matched proof", "C−D · Remaining gap"} {
		show(name, v[i].median()-v[i+1].median(), part[i], v[i].sub(v[i+1]))
	}
	show("A−D · Total", a-d, percent(a-d, a-d), v[0].sub(v[3]))
	imports := v[5].median() - v[6].median()
	show("B0−C0 · Imports only", imports, percent(imports, a-d), v[5].sub(v[6]))
	fmt.Fprintf(out, "\nThe import-only contrast B0−C0 is **%s** of B−C. It overlaps the matched comparison and is excluded from the sum.\n", percent(imports, b-c))
}

func report(rows []run.Sample) map[string][]byte {
	var md, table bytes.Buffer
	cw := csv.NewWriter(&table)
	cw.Write([]string{"source_sha", "started_utc", "round", "tool", "mode", "wall_ns", "user_ns", "sys_ns", "cpu_ns", "peak_rss_kib"})
	var cols [3][]series
	for i := range cols {
		cols[i] = make([]series, len(names))
	}
	num := func(x int64) string { return strconv.FormatInt(x, 10) }
	for _, s := range rows {
		p := s.Steps[0]
		cw.Write([]string{s.SourceSHA, s.Started.UTC().Format(time.RFC3339Nano), strconv.Itoa(s.Round), s.Tool, s.Mode, num(p.Wall), num(p.User), num(p.Sys), num(p.User + p.Sys), num(p.RSS)})
		i, j := slices.Index(names, s.Tool+"/"+s.Mode), s.Round-1
		cols[0][i][j] = float64(p.Wall) / 1e6
		cols[1][i][j] = float64(p.User+p.Sys) / 1e6
		cols[2][i][j] = float64(p.RSS) / 1024
	}
	cw.Flush()
	fmt.Fprintf(&md, "# Matched proof and import costs\n\nSource `%s` · 20 rounds · [Raw samples](samples.jsonl) · [CSV](samples.csv)\n\n", rows[0].SourceSHA)
	md.WriteString("![Wall time for proof and import variants](ablation.svg)\n\n")
	md.WriteString("Each cell shows the median and p95. CPU combines user and system time.\n\n")
	md.WriteString("| ID | Condition | Wall (ms) | CPU (ms) | Peak RSS (MiB) |\n|---|---|---:|---:|---:|\n")
	for i, name := range names {
		fmt.Fprintf(&md, "| %s | %s |", labels[i], name)
		for _, col := range cols {
			fmt.Fprintf(&md, " %.3f / %.3f |", col[i].median(), col[i].percentile(95))
		}
		md.WriteByte('\n')
	}
	md.WriteString("\n## What changes across comparisons?\n\n")
	md.WriteString("Subtracting condition medians gives three signed differences that sum to A−D. Shares use cumulative rounding to two decimals. A zero denominator gives n/a. " +
		"Paired differences subtract observations from the same round before taking the median. Their medians need not add up. Q1 and Q3 describe the middle of the observed distribution. " +
		"All percentiles use nearest rank. The median averages the two middle observations.\n\n" +
		"RSS differences compare whole-process peaks. They cannot measure memory allocated by a particular proof stage.\n")
	for i, title := range []string{"Wall time (ms)", "CPU time (ms)", "Peak RSS (MiB)"} {
		contrasts(&md, title, cols[i])
	}
	return map[string][]byte{"samples.csv": table.Bytes(), "summary.md": md.Bytes(), "ablation.svg": chart(cols[0])}
}

func chart(wall []series) []byte {
	var b bytes.Buffer
	var limit float64
	for _, s := range wall {
		limit = max(limit, s.percentile(95))
	}
	b.WriteString(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 900 505" role="img" aria-labelledby="title desc">
<title id="title">Wall time in milliseconds</title>
<desc id="desc">Bars show median elapsed time. Dots show p95. Each condition has twenty samples on the same linear scale.</desc>
<rect width="900" height="505" rx="14" fill="#f8fafc"/>
<g font-family="system-ui,sans-serif" font-size="16" fill="#142339">
<text x="24" y="39" font-size="24" font-weight="650">Wall time (ms)</text>
<text x="875" y="38" text-anchor="end">20 paired rounds</text>
<g font-size="14" fill="#475569">
<text x="24" y="77">ID</text><text x="96" y="77">Condition</text>
<text x="260" y="77">Bar = median · dot = p95</text>
<text x="762" y="77" text-anchor="end">Median</text><text x="875" y="77" text-anchor="end">p95</text>
</g>
<path d="M24 53H875 M24 247H875 M24 405H875 M260 88V485 M460 88V485 M660 88V485" stroke="#dbe3ed"/>
`)
	for i, s := range wall {
		color := "#1d4ed8"
		if i == 3 || i == 7 {
			color = "#047857"
		} else if i >= 8 {
			color = "#64748b"
		}
		med, p95 := s.median(), s.percentile(95)
		w, x := 400*med/limit, 260+400*p95/limit
		fmt.Fprintf(&b, `<g transform="translate(0 %d)">
<text x="24" y="5" font-weight="600">%s</text><text x="96" y="5">%s</text>
<rect x="260" y="-8" width="%.3f" height="16" rx="2" fill="%s"/>
<line x1="%.3f" x2="%.3f" stroke="%s" stroke-width="2"/>
<circle cx="%.3f" r="5" stroke="white" fill="%s"/>
<g font-family="monospace" text-anchor="end">
<text x="762" y="5">%.3f</text><text x="875" y="5">%.3f</text>
</g></g>
`, 110+39*i, labels[i], names[i], w, color, 260+w, x, color, x, color, med, p95)
	}
	b.WriteString("</g>\n</svg>\n")
	return b.Bytes()
}

func main() {
	dir := flag.String("dir", "", "directory containing samples.jsonl")
	flag.Parse()
	if *dir == "" || flag.NArg() != 0 {
		log.Fatal("usage: ablation-report -dir DIRECTORY")
	}
	f, err := os.Open(filepath.Join(*dir, "samples.jsonl"))
	if err != nil {
		log.Fatal(err)
	}
	rows, err := read(f)
	f.Close()
	if err != nil {
		log.Fatal(err)
	}
	for name, data := range report(rows) {
		if err := os.WriteFile(filepath.Join(*dir, name), data, 0644); err != nil {
			log.Fatal(err)
		}
	}
}
