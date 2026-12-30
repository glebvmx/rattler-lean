// SPDX-License-Identifier: Apache-2.0
// Command bench times direct Linux processes. Hooks run outside the timers.
package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"log"
	"math"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strconv"
	"syscall"
	"time"

	"github.com/glebvmx/rattler-lean/cmd/internal/run"
)

type recipe struct {
	Dir    string `json:"dir"`
	env    []string
	direct []string
	Cold   [][]string `json:"cold"`
	Warm   [][]string `json:"warm"`
	Cached [][]string `json:"cached"`
}

func (r recipe) commands(mode string) [][]string {
	switch mode {
	case "cold":
		return r.Cold
	case "warm":
		return r.Warm
	case "imports", "proof":
		return [][]string{r.direct}
	default:
		return r.Cached
	}
}

func load(data []byte) (map[string]recipe, error) {
	var cfg map[string]recipe
	d := json.NewDecoder(bytes.NewReader(data))
	d.DisallowUnknownFields()
	if err := d.Decode(&cfg); err != nil {
		return nil, err
	}
	if d.Decode(new(any)) != io.EOF || len(cfg) != len(run.Tools) {
		return nil, errors.New("expected a single object with lean and antt recipes")
	}
	var unset string
	expand := func(key string) string {
		v, ok := os.LookupEnv(key)
		if !ok {
			unset = key
		}
		return v
	}
	for _, tool := range run.Tools {
		r := cfg[tool]
		r.Dir = os.Expand(r.Dir, expand)
		if r.Dir == "" {
			return nil, fmt.Errorf("missing %s working directory", tool)
		}
		for _, mode := range run.Modes {
			commands := r.commands(mode)
			if len(commands) < 1 || len(commands) > 2 {
				return nil, fmt.Errorf("%s/%s needs one or two commands", tool, mode)
			}
			for _, argv := range commands {
				for i := range argv {
					argv[i] = os.Expand(argv[i], expand)
				}
				if len(argv) == 0 || argv[0] == "" {
					return nil, fmt.Errorf("missing executable for %s/%s", tool, mode)
				}
			}
		}
		cfg[tool] = r
	}
	if unset != "" {
		return nil, fmt.Errorf("undefined variable %s", unset)
	}
	return cfg, nil
}

func measure(r recipe, argv []string) (run.Step, error) {
	cmd := exec.Command(argv[0], argv[1:]...)
	cmd.Dir, cmd.Stdout, cmd.Stderr = r.Dir, os.Stdout, os.Stderr
	if len(r.env) > 0 {
		cmd.Env = append(cmd.Environ(), r.env...)
	}
	start := time.Now()
	err := cmd.Run()
	s := run.Step{Wall: time.Since(start).Nanoseconds(), Exit: -1}
	if p := cmd.ProcessState; p != nil {
		s.Exit = p.ExitCode()
		s.User, s.Sys = p.UserTime().Nanoseconds(), p.SystemTime().Nanoseconds()
		s.RSS = p.SysUsage().(*syscall.Rusage).Maxrss
	}
	return s, err
}

func attempt(s *run.Sample, r recipe, hook string) error {
	call := func(phase string) error {
		cmd := exec.Command("bash", hook, phase, s.Tool, s.Mode, strconv.Itoa(s.Round))
		cmd.Stdout, cmd.Stderr = os.Stdout, os.Stderr
		return cmd.Run()
	}
	s.Started, s.Status = time.Now().UTC(), "prepare_failed"
	if err := call("prepare"); err != nil {
		return err
	}
	s.Started, s.Status = time.Now().UTC(), "command_failed"
	for _, argv := range r.commands(s.Mode) {
		step, err := measure(r, argv)
		s.Steps = append(s.Steps, step)
		if err != nil {
			return err
		}
	}
	s.Status = "verify_failed"
	if err := call("verify"); err != nil {
		return err
	}
	s.Status = "ok"
	return nil
}

func collect(cfg map[string]recipe, hook, out, sha string, rounds int) error {
	return series(hook, out, sha, rounds, run.PerRound, run.Position, func(s run.Sample) recipe {
		return cfg[s.Tool]
	})
}

func series(hook, out, sha string, rounds, width int, position func(int) (int, string, string), command func(run.Sample) recipe) error {
	if err := os.MkdirAll(out, 0755); err != nil {
		return err
	}
	f, err := os.OpenFile(filepath.Join(out, "samples.jsonl"), os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0644)
	if err != nil {
		return err
	}
	defer f.Close()
	enc := json.NewEncoder(f)
	for i := 0; i < rounds*width; i++ {
		s := run.Sample{SourceSHA: sha, Rounds: rounds}
		s.Round, s.Tool, s.Mode = position(i)
		log.Printf("round %d/%d %s %s", s.Round, rounds, s.Tool, s.Mode)
		attemptErr := attempt(&s, command(s), hook)
		if err := enc.Encode(s); err != nil {
			return err
		}
		if err := f.Sync(); err != nil {
			return err
		}
		if attemptErr != nil {
			return fmt.Errorf("%s: %w", s.Status, attemptErr)
		}
	}
	return nil
}

func main() {
	ablation := flag.Bool("ablation", false, "use paired Mathlib and import controls")
	config := flag.String("config", "ci/bench.json", "JSON recipes for lean and antt")
	hook := flag.String("hook", "ci/bench-hook.sh", "Bash hook for prepare and verify")
	out := flag.String("out", "results/run", "output directory without samples.jsonl")
	n := flag.Int("n", 20, "rounds per tool and mode")
	sha := flag.String("sha", "", "full source commit SHA")
	flag.Parse()
	if runtime.GOOS != "linux" || *n < 1 || *n > math.MaxInt/max(run.PerRound, len(conditions)) || !run.SHA.MatchString(*sha) || flag.NArg() != 0 {
		log.Fatal("requires Linux, -sha <40 lowercase hex digits> and a positive round count")
	}
	if *ablation {
		if !filepath.IsAbs(os.Getenv("RUN")) || os.Getenv("MATHLIB_PATH") == "" {
			log.Fatal("use ci/ablation.sh to prepare RUN and MATHLIB_PATH")
		}
		if err := series(*hook, *out, *sha, *n, len(conditions), position, experiment); err != nil {
			log.Fatal(err)
		}
		return
	}
	data, err := os.ReadFile(*config)
	if err != nil {
		log.Fatal(err)
	}
	cfg, err := load(data)
	if err != nil {
		log.Fatal(err)
	}
	if err := collect(cfg, *hook, *out, *sha, *n); err != nil {
		log.Fatal(err)
	}
}
