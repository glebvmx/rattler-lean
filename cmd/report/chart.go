// SPDX-License-Identifier: Apache-2.0
package main

import (
	"bytes"
	"fmt"
)

var label = map[string]string{"lean": "Lean 4", "antt": "AnTT"}

// All labels are fixed strings or formatted numbers, never raw command inputs.
func chart(m metric, groups []group, n int) []byte {
	var limit float64
	for _, g := range groups {
		limit = max(limit, g.p95)
	}
	if limit == 0 {
		limit = 1 // Zero CPU ticks are possible for very short commands.
	}
	var out bytes.Buffer
	fmt.Fprintf(&out, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 900 408" role="img" aria-labelledby="title desc">
<title id="title">%s (%s)</title>
<desc id="desc">Median bars with p95 markers. Each row has %d samples. All bars share a linear scale starting at zero.</desc>
<rect width="900" height="408" rx="14" fill="#f8fafc"/>
<g font-family="system-ui, sans-serif" font-size="16" fill="#142339">
<text x="26" y="40" font-size="24" font-weight="650">%s (%s)</text>
<text x="874" y="38" font-size="15" text-anchor="end" fill="#475569">n = %d per row</text>
<path d="M26 57H874 M26 189H874 M26 289H874" stroke="#cbd5e1"/>
<g fill="#475569" font-size="14">
<text x="26" y="83">Mode</text>
<text x="112" y="83">Tool</text>
<text x="192" y="83">Bar = median · dot = p95</text>
<text x="751" y="83" text-anchor="end">Median</text>
<text x="874" y="83" text-anchor="end">p95</text>
</g>
<path d="M192 96V384 M302 96V384 M412 96V384 M522 96V384 M632 96V384" stroke="#e2e8f0"/>
`, m.name, m.unit, n, m.name, m.unit, n)
	for i, g := range groups {
		y := 119 + i/2*100 + i%2*40
		color := "#1d4ed8"
		if g.tool == "antt" {
			color = "#047857"
		}
		if i%2 == 0 {
			fmt.Fprintf(&out, "<text x=\"26\" y=\"%d\" font-weight=\"600\">%s</text>\n", y+25, g.mode)
		}
		width := 440 * g.median / limit
		end := 192 + 440*g.p95/limit
		fmt.Fprintf(&out, `<g transform="translate(0 %d)">
<text x="112" y="5" fill="%s" font-weight="600">%s</text>
<rect x="192" y="-8" width="%.3f" height="16" rx="2" fill="%s"/>
<line x1="%.3f" x2="%.3f" stroke="%s" stroke-width="2"/>
<circle cx="%.3f" r="5" stroke="#f8fafc" stroke-width="1.5" fill="%s"/>
<g text-anchor="end" font-family="monospace">
<text x="751" y="5">%.3f</text>
<text x="874" y="5">%.3f</text>
</g>
</g>
`, y, color, label[g.tool], width, color, 192+width, end, color, end, color, g.median, g.p95)
	}
	out.WriteString("</g>\n</svg>\n")
	return out.Bytes()
}
