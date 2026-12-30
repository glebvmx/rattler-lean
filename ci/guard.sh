#!/usr/bin/env bash
set -euo pipefail
if git grep -nE '(^|[^[:alnum:]_])(sorry|sorryAx|admit|axiom|native_decide|trustEvalAsAxioms|allow-holes|allow-axioms)([^[:alnum:]_]|$)' -- '*.lean' '*.antt' antt/antt-project.json; then
  exit 1
fi
test -z "$(gofmt -l cmd)"
go test -count=1 ./...
go vet ./...
if [[ -f results/v0.1.0/samples.jsonl ]]; then
  dir=$(mktemp -d)
  trap 'rm -rf "$dir"' EXIT
  cp results/v0.1.0/samples.jsonl "$dir"
  go run ./cmd/report -dir "$dir"
  test "$(wc -l < "$dir/samples.jsonl")" = 120
  for path in "$dir"/*; do cmp "$path" "results/v0.1.0/$(basename "$path")"; done
  (cd results/v0.1.0; sha256sum -c SHA256SUMS)
  if [[ -d results/mathlib ]]; then
    ref=results/mathlib
    (cd "$ref"; sha256sum -c SHA256SUMS)
    mkdir "$dir/mathlib"
    cp "$ref/samples.jsonl" "$dir/mathlib/"
    go run ./cmd/ablation-report -dir "$dir/mathlib"
    for path in "$dir/mathlib"/*; do cmp "$path" "$ref/$(basename "$path")"; done
    # Same test bed, package revision and five executables as the baseline.
    cmp <(head -17 results/v0.1.0/environment.txt) <(head -17 "$ref/environment.txt")
    for n in 0 10; do
      test "$(grep -c "^src/Proof.antt: $n declaration(s) admitted, 0 rejected, 0 with holes$" "$ref/full.log")" = 20
    done
    test "$(grep -c '^src/Model.antt: .*unchanged since it was last checked' "$ref/full.log")" = 40
    awk -F, 'NR > 1 {
      if ($1 !~ /^[123]$/ || $2 !~ /^(release|matched|core|antt)$/ ||
          $3 !~ /^(proof|imports)$/ || seen[$1,$2,$3]++ || $4 <= 0 || $5 <= 0 ||
          ($9 > 0) != ($2 == "release" || $2 == "matched")) bad=1
    } END {exit bad || NR != 25}' "$ref/residency.csv"
  fi
fi
while read -r doc; do
  while read -r link; do
    case "$link" in http*|\#*) continue ;; esac
    test -e "$(dirname "$doc")/${link%%#*}" || { echo "Broken link $doc $link"; exit 1; }
  done < <(grep -Eo '\]\([^)]+\)' "$doc" | cut -c3- | sed 's/)$//')
done < <(git ls-files '*.md')
