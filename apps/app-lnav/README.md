# app-lnav

Navigate log files from the terminal: parse timestamps and severity levels, filter and highlight matching lines, summarize levels, and run a compact SQL `SELECT` dialect over parsed entries.

Logs may be plain text, syslog-style, or JSON objects. Extra `key=value` tokens and JSON properties are available as query fields.

## Usage

```sh
rb run src/app-lnav.rb [options] FILE [FILE...]
```

## Options

| Option | Description |
| --- | --- |
| `--level LIST` | Keep levels such as `ERROR,WARN` or `INFO`. |
| `--filter TEXT` | Keep lines containing `TEXT`. Repeatable; all terms must match. |
| `--regex PATTERN` | Keep lines matching a regular expression. |
| `--logger NAME` | Keep lines whose logger contains `NAME`. |
| `--since STAMP` | Keep lines at or after `STAMP`. |
| `--until STAMP` | Keep lines at or before `STAMP`. |
| `--field NAME=VALUE` | Keep lines whose parsed field equals `VALUE`. Repeatable. |
| `--query SQL` | Run a SQL `SELECT` over the parsed lines. |
| `--limit N` | Show at most `N` lines or query rows. |
| `--stats` | Print totals, time bounds, and level counts. |
| `--raw` | Print original lines instead of formatted output. |
| `--source` | Show the source file for each line. |
| `--color` / `--no-color` | Enable or disable ANSI severity highlighting. |
| `--numbers` / `--no-numbers` | Show or hide line numbers. |
| `--json` | Emit parsed entries or query rows as JSON. |
| `--help` | Print usage. |
| `--version` | Print the version. |

## SQL

Only `SELECT ... FROM logs` is supported. The source name `logs` is required.

```sql
SELECT line, timestamp, level, logger, message
FROM logs
WHERE level IN ('ERROR', 'WARN') AND message LIKE '%failed%'
ORDER BY line DESC
LIMIT 20;
```

Supported clauses: `WHERE`, `GROUP BY`, `ORDER BY`, `LIMIT`, and `DISTINCT` inside aggregate functions.

Supported predicates: `=`, `!=`, `>`, `>=`, `<`, `<=`, `LIKE`, `IN`, `IS NULL`, `IS NOT NULL`, `AND`, `OR`, `NOT`, and parentheses.

Supported scalar functions: `lower`, `upper`, `length`, `trim`.

Supported aggregates: `count`, `sum`, `avg`, `min`, `max`. Aggregate queries group implicitly when no `GROUP BY` is present.

Columns may be built-in fields (`line`, `timestamp`, `level`, `logger`, `message`, `raw`, `source`) or parsed extra fields.

## Examples

```sh
rb run src/app-lnav.rb --level ERROR --stats app.log
rb run src/app-lnav.rb --filter timeout --since "2026-01-02 03:00" app.log
rb run src/app-lnav.rb --field user=alice --regex "code=5[0-9][0-9]" app.log
rb run src/app-lnav.rb --query \
  "SELECT logger, count(*) AS n FROM logs GROUP BY logger ORDER BY n DESC" app.log
rb run src/app-lnav.rb --query \
  "SELECT level, avg(code) AS mean FROM logs WHERE code IS NOT NULL GROUP BY level" app.log
```

## Parsing

Timestamps currently recognized:

- ISO-like `YYYY-MM-DD HH:MM:SS` with optional fractional seconds and `T` separator.
- Syslog `Mon DD HH:MM:SS`.
- Time-only `HH:MM:SS`.

Levels are normalized to `TRACE`, `DEBUG`, `INFO`, `NOTICE`, `WARN`, `ERROR`, `CRITICAL`, `FATAL`, or `UNKNOWN`. Common aliases such as `warning`, `err`, `crit`, and `emergency` are accepted. Bracketed levels and `key=value` fields are extracted from the remainder of each line.

## Tests

Run from this directory:

```sh
rb test
```
