//go:build ruleguard

// Package gorules holds the review rules that no upstream linter implements.
// The ruleguard check of gocritic interprets these rules, and the build tag
// keeps the file out of every binary. The DSL package must still be in
// go.mod, because the type check of the rules needs it.
//
// A rule belongs here only if a local AST pattern can express it. This DSL
// cannot express a rule that needs flow analysis across statements. An example
// is "this rows iteration is never followed by rows.Err()". Such rules stay
// manual-review items.
package gorules

import "github.com/quasilyte/go-ruleguard/dsl"

// errorLoggedAndReturned finds an error that the code reports twice. If code
// writes an error to the log and also returns it, a reader of the log counts
// it twice. The rule matches only if the returned value is the error itself.
// Code that logs the error and then uses a fallback handles the error once.
// The rule must not report that code.
func errorLoggedAndReturned(m dsl.Matcher) {
	m.Match(
		`if $err != nil { $log.Printf($*_); return $err }`,
		`if $err != nil { $log.Println($*_); return $err }`,
		`if $err != nil { $log.Print($*_); return $err }`,
		`if $err != nil { $log.Error($*_); return $err }`,
		`if $err != nil { $log.Errorf($*_); return $err }`,
		`if $err != nil { $log.Printf($*_); return $*_, $err }`,
		`if $err != nil { $log.Println($*_); return $*_, $err }`,
		`if $err != nil { $log.Print($*_); return $*_, $err }`,
		`if $err != nil { $log.Error($*_); return $*_, $err }`,
		`if $err != nil { $log.Errorf($*_); return $*_, $err }`,
	).
		Where(m["err"].Type.Is(`error`)).
		Report(`error is logged and returned: handle it once — log at the boundary or propagate, never both`)
}

// httpErrorWithoutReturn finds a handler that writes an error response and
// then continues. The handler then writes a second time to the same
// ResponseWriter.
func httpErrorWithoutReturn(m dsl.Matcher) {
	m.Match(`if $*_ { $*_; http.Error($w, $*_) }`).
		Where(m["w"].Type.Implements(`net/http.ResponseWriter`)).
		Report(`http.Error does not stop the handler: add a return, or the response is written twice`)
}

// stringConcatInLoop finds string concatenation in a loop, which has
// quadratic cost.
func stringConcatInLoop(m dsl.Matcher) {
	m.Match(
		`for { $*_; $s += $_; $*_ }`,
		`for $*_; $*_; $*_ { $*_; $s += $_; $*_ }`,
		`for $_, $_ := range $_ { $*_; $s += $_; $*_ }`,
		`for $_ := range $_ { $*_; $s += $_; $*_ }`,
	).
		Where(m["s"].Type.Is(`string`)).
		Report(`string concatenation in a loop is quadratic: use strings.Builder, with Grow when the size is known`)
}

// httpClientWithoutTimeout finds an http.Client that has no Timeout. Such a
// client waits without a time limit.
func httpClientWithoutTimeout(m dsl.Matcher) {
	m.Match(
		`http.Client{}`,
		`http.Client{Transport: $_}`,
		`http.Client{Transport: $_, $*_}`,
	).
		Where(!m.File().Name.Matches(`_test\.go$`)).
		Report(`http.Client without Timeout blocks forever on a stalled peer: set Timeout explicitly`)
}

// timeComparedWithOperator finds == and != on time.Time values. These
// operators also compare the monotonic clock reading and the location. Thus a
// parsed timestamp does not equal a time.Now() value for the same instant.
func timeComparedWithOperator(m dsl.Matcher) {
	m.Match(`$t0 == $t1`, `$t0 != $t1`).
		Where(m["t0"].Type.Is(`time.Time`) && m["t1"].Type.Is(`time.Time`)).
		Report(`compare time.Time with Equal: == also compares the monotonic clock and the location`)
}

// floatMoney finds money amounts held in binary floating point. The name list
// is narrow on purpose. The names "cost", "sum", "total" and "fee" also apply
// to token counters and provider telemetry, where a float is the correct type.
func floatMoney(m dsl.Matcher) {
	m.Match(`var $name $t = $_`, `var $name $t`).
		Where(m["t"].Type.Is(`float64`) &&
			m["name"].Text.Matches(`(?i)(amount|price|balance|payment|money|invoice|refund)`)).
		Report(`money in float64 loses fractions: store integer minor units or use a decimal type`)
}

// sleepInProductionCode finds a time.Sleep call that code uses for
// synchronisation.
func sleepInProductionCode(m dsl.Matcher) {
	m.Match(`time.Sleep($_)`).
		Where(!m.File().Name.Matches(`_test\.go$`)).
		Report(`time.Sleep as synchronisation: wait on a channel, a context, or a timer instead`)
}

// The rules below are absent on purpose. Do not add them:
//
//   - unbounded errgroup fan-out: a local pattern cannot tell if the code
//     calls SetLimit later, so the rule would report correct code.
//   - detached context.Background() deep in a call chain: the contextcheck
//     linter decides this with real flow analysis.
//   - a nil check next to len(): staticcheck S1009 reports it.
//   - a rows.Next() loop with no rows.Err() after it: the check needs flow
//     analysis across statements, which this DSL cannot express.
//
// The first three rules would only add false or duplicate findings. The last
// item is a real gap. It stays a manual-review item until a go/analysis
// analyzer covers it.
