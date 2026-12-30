// SPDX-License-Identifier: Apache-2.0
// Package run defines the JSON Lines exchange between the Linux runner and the
// offline report generator. Each record describes one attempted measurement.
package run

import (
	"encoding/json"
	"errors"
	"regexp"
	"time"
)

var (
	Tools = [...]string{"lean", "antt"}
	Modes = [...]string{"cold", "warm", "cached"}
	SHA   = regexp.MustCompile("^[0-9a-f]{40}$")
)

const PerRound = len(Tools) * len(Modes)

// Position alternates the leading tool after every round.
func Position(i int) (int, string, string) {
	round := i / PerRound
	return round + 1, Tools[(i+round)%len(Tools)], Modes[i%PerRound/len(Tools)]
}

type Sample struct {
	SourceSHA string    `json:"source_sha"`
	Rounds    int       `json:"rounds"`
	Round     int       `json:"round"`
	Tool      string    `json:"tool"`
	Mode      string    `json:"mode"`
	Started   time.Time `json:"started_utc"`
	Steps     []Step    `json:"steps"`
	Status    string    `json:"status"`
}

// The order of the steps is the order of direct commands in the pinned recipe.
type Step struct {
	Wall int64 `json:"wall_ns"`
	User int64 `json:"user_ns"`
	Sys  int64 `json:"sys_ns"`
	RSS  int64 `json:"peak_rss_kib"`
	Exit int   `json:"exit_code"`
}

// Reject missing counters rather than treating absent CPU times as real zeros.
func (s *Step) UnmarshalJSON(data []byte) error {
	type fields Step
	var v fields
	var raw map[string]json.RawMessage
	if err := json.Unmarshal(data, &v); err != nil {
		return err
	}
	if err := json.Unmarshal(data, &raw); err != nil {
		return err
	}
	for _, name := range []string{"wall_ns", "user_ns", "sys_ns", "peak_rss_kib", "exit_code"} {
		if len(raw[name]) == 0 || string(raw[name]) == "null" {
			return errors.New("missing " + name)
		}
	}
	if len(raw) != 5 {
		return errors.New("unexpected field in timed step")
	}
	*s = Step(v)
	return nil
}
