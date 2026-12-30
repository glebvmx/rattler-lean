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
fi
while read -r doc; do
  while read -r link; do
    case "$link" in http*|\#*) continue ;; esac
    test -e "$(dirname "$doc")/${link%%#*}" || { echo "Broken link $doc $link"; exit 1; }
  done < <(grep -Eo '\]\([^)]+\)' "$doc" | cut -c3- | sed 's/)$//')
done < <(git ls-files '*.md')
