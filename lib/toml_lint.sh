#!/usr/bin/env bash
# Shared parsing helpers for bin/tomlcheck.

TC_PROBLEMS=0
TC_MAX=1000
TC_QUIET=0
TC_KEY=""
TC_VALUE=""

tc_report() {
  local file="$1"
  local line="$2"
  local message="$3"
  TC_PROBLEMS=$((TC_PROBLEMS + 1))
  if [ "$TC_MAX" -gt 0 ] && [ "$TC_PROBLEMS" -gt "$TC_MAX" ]; then
    return 0
  fi
  if [ "$TC_QUIET" -eq 1 ]; then
    return 0
  fi
  printf '%s:%s: %s\n' "$file" "$line" "$message" >&2
}

tc_trim() {
  local text="$1"
  text="${text#"${text%%[![:space:]]*}"}"
  text="${text%"${text##*[![:space:]]}"}"
  printf '%s' "$text"
}

tc_strip_comment() {
  local input="$1"
  local out=""
  local ch=""
  local quote=""
  local i=0
  while [ "$i" -lt "${#input}" ]; do
    ch="${input:$i:1}"
    if [ -n "$quote" ]; then
      out+="$ch"
      if [ "$ch" = "$quote" ]; then
        quote=""
      fi
    else
      case "$ch" in
        '"'|"'")
          quote="$ch"
          out+="$ch"
          ;;
        '#')
          break
          ;;
        *)
          out+="$ch"
          ;;
      esac
    fi
    i=$((i + 1))
  done
  printf '%s' "$out"
}

tc_split_pair() {
  local input="$1"
  local ch=""
  local quote=""
  local key=""
  local i=0
  TC_KEY=""
  TC_VALUE=""
  while [ "$i" -lt "${#input}" ]; do
    ch="${input:$i:1}"
    if [ -n "$quote" ]; then
      key+="$ch"
      if [ "$ch" = "$quote" ]; then
        quote=""
      fi
    elif [ "$ch" = '"' ] || [ "$ch" = "'" ]; then
      quote="$ch"
      key+="$ch"
    elif [ "$ch" = "=" ]; then
      TC_KEY="$(tc_trim "$key")"
      TC_VALUE="$(tc_trim "${input:$((i + 1))}")"
      return 0
    else
      key+="$ch"
    fi
    i=$((i + 1))
  done
  return 1
}

tc_quotes_balanced() {
  local value="$1"
  local ch=""
  local quote=""
  local i=0
  while [ "$i" -lt "${#value}" ]; do
    ch="${value:$i:1}"
    if [ -n "$quote" ]; then
      if [ "$ch" = "$quote" ]; then
        quote=""
      fi
    else
      case "$ch" in
        '"'|"'")
          quote="$ch"
          ;;
      esac
    fi
    i=$((i + 1))
  done
  [ -z "$quote" ]
}

tc_brackets_balanced() {
  local value="$1"
  local ch=""
  local quote=""
  local depth=0
  local i=0
  while [ "$i" -lt "${#value}" ]; do
    ch="${value:$i:1}"
    if [ -n "$quote" ]; then
      if [ "$ch" = "$quote" ]; then
        quote=""
      fi
    else
      case "$ch" in
        '"'|"'")
          quote="$ch"
          ;;
        '['|'{')
          depth=$((depth + 1))
          ;;
        ']'|'}')
          depth=$((depth - 1))
          ;;
      esac
    fi
    i=$((i + 1))
  done
  [ "$depth" -eq 0 ]
}

tc_config_int() {
  local file="$1"
  local key="$2"
  local fallback="$3"
  local value=""
  value="$(sed -n 's/.*"'"$key"'"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$file" 2>/dev/null | head -n 1)"
  if [ -n "$value" ]; then
    printf '%s' "$value"
  else
    printf '%s' "$fallback"
  fi
}

tc_check_file() {
  local file="$1"
  local lineno=0
  local table=""
  local line=""
  local stripped=""
  local key=""
  local value=""
  local name=""
  local count=0
  local -A seen=()
  local -A arrays=()

  if [ ! -r "$file" ]; then
    printf 'tomlcheck: cannot read %s\n' "$file" >&2
    TC_PROBLEMS=$((TC_PROBLEMS + 1))
    return 1
  fi

  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno + 1))
    stripped="$(tc_trim "$(tc_strip_comment "$line")")"
    if [ -z "$stripped" ]; then
      continue
    fi

    case "$stripped" in
      '[['*']]')
        name="$(tc_trim "${stripped:2:${#stripped}-4}")"
        count="${arrays[$name]:-0}"
        arrays[$name]=$((count + 1))
        table="$name#${arrays[$name]}"
        continue
        ;;
      '['*)
        case "$stripped" in
          *']')
            name="$(tc_trim "${stripped:1:${#stripped}-2}")"
            table="$name"
            ;;
          *)
            tc_report "$file" "$lineno" "unterminated table header"
            ;;
        esac
        continue
        ;;
    esac

    if ! tc_split_pair "$stripped"; then
      tc_report "$file" "$lineno" "expected key = value"
      continue
    fi
    key="$TC_KEY"
    value="$TC_VALUE"
    if [ -z "$key" ]; then
      tc_report "$file" "$lineno" "empty key before '='"
      continue
    fi
    if ! tc_quotes_balanced "$value"; then
      tc_report "$file" "$lineno" "unbalanced quotes in value"
    fi
    if ! tc_brackets_balanced "$value"; then
      tc_report "$file" "$lineno" "unbalanced brackets in value"
    fi
    name="${table:+$table.}$key"
    if [ -n "${seen[$name]+set}" ]; then
      tc_report "$file" "$lineno" "duplicate key '$name' (first on line ${seen[$name]})"
    else
      seen[$name]="$lineno"
    fi
  done < "$file"
  return 0
}
