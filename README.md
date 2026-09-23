# tomlcheck-sh

Small bash linter for TOML files. It walks a file line by line, tracks the
current table scope and reports duplicate keys, unterminated table headers and
unbalanced quotes or brackets. Built for pre-commit hooks and CI jobs that only
have a POSIX shell available.

## Behaviour

- Keys are compared per table, so `[server] port` and `[client] port` are distinct.
- Array-of-tables headers (`[[job]]`) start a fresh scope on every occurrence.
- `#` inside quoted strings is treated as data, not as a comment start.
- Values are checked for balanced quotes and brackets before the key is recorded.
- Problems print as `path:line: message` on stderr; the exit code is 1.
- `--quiet` keeps the summary line and drops the per-line diagnostics.

## Usage

```sh
bin/tomlcheck config/app.toml config/ci.toml
bin/tomlcheck --config config/tomlcheck.json -q pyproject.toml
```

Sample output:

```
config/app.toml:14: duplicate key 'server.port' (first on line 9)
config/ci.toml:3: unbalanced quotes in value
checked 2 file(s), 2 problem(s)
```

Exit codes: `0` clean, `1` problems found, `2` usage error or unreadable input.

## Caveats

- The parser is line oriented; multi-line arrays and multi-line strings are not joined.
- Only duplicate keys, headers, quotes and brackets are checked, not value types.
- A missing file is reported and counted, but the remaining files are still checked.

## Tests

```sh
tests/run_tests.sh
```
