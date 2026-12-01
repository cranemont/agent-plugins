#!/usr/bin/env bash
# ADR 캐논 도구: new(생성) / index(목록 재생성) / check(규약 검사)
# 의존성: bash 3.2+, awk, find. BSD(macOS)/GNU 겸용.
set -euo pipefail

usage() {
  cat >&2 <<'EOF'
usage:
  adr.sh new <english-kebab-slug> [한국어 제목]   다음 번호로 새 ADR 스캐폴드 생성
  adr.sh index [--check]                          README.md 목록 블록 재생성 (--check는 검증만)
  adr.sh check                                    규약 검사 (frontmatter·섹션·참조·목록)
환경변수: ADR_DIR (기본: <git root>/docs/adr)
EOF
  exit 2
}

script_dir=$(cd "$(dirname "$0")" && pwd)
repo_root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
adr_dir=${ADR_DIR:-$repo_root/docs/adr}
readme=$adr_dir/README.md
begin_mark='<!-- BEGIN:adr-index -->'
end_mark='<!-- END:adr-index -->'

adr_files() {
  local dir=${1:-$adr_dir}
  [ -d "$dir" ] || return 0
  find "$dir" -maxdepth 1 -name '[0-9][0-9][0-9][0-9]-*.md' | sort
}

all_adr_files() {
  adr_files
  adr_files "$adr_dir/archive"
}

# frontmatter에서 key 값을 읽는다 (뒤따르는 주석 제거)
fm_value() {
  awk -v key="$2" '
    NR == 1 { if ($0 != "---") exit; next }
    /^---[[:space:]]*$/ { exit }
    index($0, key ":") == 1 {
      sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+#.*$/, ""); sub(/[[:space:]]+$/, "")
      print; exit
    }
  ' "$1"
}

# H1에서 제목만 뽑는다. frontmatter 안의 YAML 주석(# …)은 건너뛴다 — MADR 템플릿에 있다.
# 레거시 H1(`# 3. 제목`, `# 제목`)도 받는다.
adr_title() {
  awk '
    NR == 1 && /^---[[:space:]]*$/ { infm = 1; next }
    infm { if (/^---[[:space:]]*$/) infm = 0; next }
    /^# / {
      sub(/^#[[:space:]]+/, "")
      if (!sub(/^ADR-[0-9]+:[[:space:]]*/, "")) sub(/^[0-9]+\.[[:space:]]+/, "")
      print; exit
    }
  ' "$1"
}

# 캐논 시작 번호: frontmatter id가 adr-<번호>와 맞는 첫 파일.
# 이보다 앞 번호는 adopt 이전의 레거시다 — 불변이라 캐논에 맞춰 고칠 수 없다.
canon_start() {
  local f num first=''
  while IFS= read -r f; do
    num=$(basename "$f"); num=${num%%-*}
    if [[ -z "$first" || "$num" < "$first" ]] && [ "$(fm_value "$f" id)" = "adr-$num" ]; then
      first=$num
    fi
  done < <(all_adr_files)
  printf '%s' "$first"
}

is_legacy() { # $1 = 번호, $2 = 캐논 시작 번호 (없으면 레거시도 없다)
  [ -n "$2" ] && [ $((10#$1)) -lt $((10#$2)) ]
}

id_to_file() { # README 기준 상대 경로. 보관한 결정도 참조할 수 있다.
  local num=${1#adr-} file
  case $1 in adr-[0-9][0-9][0-9][0-9]) ;; *) return 0 ;; esac
  for file in "$adr_dir/$num"-*.md "$adr_dir/archive/$num"-*.md; do
    if [ -f "$file" ]; then printf '%s' "${file#"$adr_dir"/}"; return; fi
  done
  return 0
}

cmd_new() {
  local slug=${1:-} title=${2:-}
  [ -n "$slug" ] || usage
  printf '%s' "$slug" | grep -Eq '^[a-z0-9]+(-[a-z0-9]+)*$' \
    || { echo "error: 슬러그는 영문 kebab-case여야 한다: $slug" >&2; exit 1; }
  mkdir -p "$adr_dir"
  local last next file today
  last=$(all_adr_files | awk -F/ '{ print substr($NF, 1, 4) }' | sort -n | tail -1)
  [ "${last:-0}" != 9999 ] || { echo "error: 네 자리 ADR 번호를 모두 사용했다" >&2; return 1; }
  next=$(printf '%04d' $((10#${last:-0} + 1)))
  file=$adr_dir/$next-$slug.md
  [ -n "$title" ] || title=$slug
  today=$(date +%F)
  awk -v n="$next" -v d="$today" -v t="$title" '
    { gsub(/NNNN/, n); gsub(/YYYY-MM-DD/, d) }
    /^# ADR-/ { print "# ADR-" n ": " t; next }
    { print }
  ' "$script_dir/../references/template.md" > "$file"
  if [ -f "$readme" ]; then cmd_index; fi
  echo "created: $file"
}

cmd_index() {
  local mode=${1:-}
  [ -f "$readme" ] || { echo "error: $readme 없음 — init 플로우로 README부터 만든다" >&2; return 1; }
  grep -qF "$begin_mark" "$readme" || { echo "error: $readme 에 '$begin_mark' 마커가 없다" >&2; return 1; }
  local tmp_rows tmp_new
  tmp_rows=$(mktemp)
  tmp_new=$(mktemp)
  # shellcheck disable=SC2064 — 지역변수라 종료 시점엔 사라지므로 지금 확장해 박는다
  trap "rm -f '$tmp_rows' '$tmp_new'" EXIT
  {
    echo '| # | 제목 | 상태 | 날짜 |'
    echo '|---|---|---|---|'
    local f v base num title created sb ab state ref links one cs pairs cur
    cs=$(canon_start)
    # 레거시는 superseded_by를 받지 않는다 — 대체 관계를 새 ADR의 supersedes에서 거꾸로 찾는다.
    pairs=''
    if [ -n "$cs" ]; then
      pairs=$(while IFS= read -r f; do
        v=$(fm_value "$f" supersedes)
        [ -z "$v" ] || echo "$v $(fm_value "$f" id)"
      done < <(all_adr_files))
    fi
    while IFS= read -r f; do
      base=$(basename "$f")
      num=${base%%-*}
      title=$(adr_title "$f" | sed 's/|/\\|/g')
      if [ -z "$title" ]; then title=${base#*-}; title=${title%.md}; fi
      created=$(fm_value "$f" created)
      sb=$(fm_value "$f" superseded_by)
      ab=$(fm_value "$f" amended_by)
      cur='현행'
      if is_legacy "$num" "$cs"; then
        cur='레거시'
        [ -n "$sb" ] || sb=$(printf '%s\n' "$pairs" | awk -v t="adr-$num" '$1 == t { print $2; exit }')
      fi
      if [ -n "$sb" ]; then
        ref=$(id_to_file "$sb"); ref=${ref// /%20}; state="[$sb](${ref:-#})로 대체됨"
      elif [ -n "$ab" ]; then
        # amended_by는 다중값이다. 공백·쉼표로 갈라 전부 링크한다 —
        # 하나만 남기면 나중에 부분 번복이 하나 더 붙을 때 앞엣것이 조용히 지워진다.
        links=''
        for one in $(echo "$ab" | tr ',' ' '); do
          ref=$(id_to_file "$one")
          ref=${ref// /%20}
          links="${links:+$links · }[$one](${ref:-#})"
        done
        state="$cur · ${links}로 일부 번복"
      else
        state=$cur
      fi
      echo "| [$num](${base// /%20}) | $title | $state | $created |"
    done < <(adr_files)
  } > "$tmp_rows"
  awk -v begin="$begin_mark" -v end="$end_mark" -v rowsfile="$tmp_rows" '
    $0 == begin { print; while ((getline line < rowsfile) > 0) print line; inblock = 1; next }
    $0 == end { inblock = 0 }
    !inblock { print }
  ' "$readme" > "$tmp_new"
  if [ "$mode" = "--check" ]; then
    diff -q "$readme" "$tmp_new" >/dev/null \
      || { echo "error: 목록이 낡았다 — adr.sh index 실행" >&2; return 1; }
    echo "index: OK"
  else
    mv "$tmp_new" "$readme"
    echo "index: 재생성 완료 ($readme)"
  fi
}

cmd_check() {
  local errors=0 files f base num v sec dup cs legacy=0
  files=$(all_adr_files)
  if [ -z "$files" ]; then echo "check: ADR 없음 ($adr_dir)"; return 0; fi
  err() { echo "error: ${base:-$adr_dir} — $1" >&2; errors=$((errors + 1)); }
  base=''
  dup=$(printf '%s\n' "$files" | awk -F/ '{ print substr($NF, 1, 4) }' | sort | uniq -d)
  [ -z "$dup" ] || err "번호 중복: $(echo $dup)"
  cs=$(canon_start)
  while IFS= read -r f; do
    base=$(basename "$f")
    num=${base%%-*}
    if is_legacy "$num" "$cs"; then legacy=$((legacy + 1)); continue; fi
    printf '%s' "$base" | grep -Eq '^[0-9]{4}-[a-z0-9]+(-[a-z0-9]+)*\.md$' \
      || err "파일명이 NNNN-english-kebab.md 형식이 아니다"
    [ "$(head -1 "$f")" = "---" ] || err "frontmatter가 없다"
    v=$(awk '
      NR == 1 { next }
      /^---[[:space:]]*$/ { exit }
      /^[A-Za-z_-]+:/ {
        key = $0; sub(/:.*/, "", key)
        if (key !~ /^(id|created|supersedes|superseded_by|amended_by)$/) print key
      }
    ' "$f")
    [ -z "$v" ] || err "허용되지 않는 frontmatter 키: $(echo $v) — 캐논은 id/created/supersedes/superseded_by/amended_by만 (status류 현재시제 필드 금지)"
    [ "$(fm_value "$f" id)" = "adr-$num" ] || err "id가 adr-$num 이 아니다"
    printf '%s' "$(fm_value "$f" created)" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' \
      || err "created가 YYYY-MM-DD가 아니다"
    grep -q "^# ADR-$num: " "$f" || err "H1이 '# ADR-$num: 제목' 형식이 아니다"
    for sec in '## 맥락' '## 결정' '## 기각한 대안' '## 결과'; do
      grep -q "^$sec" "$f" || err "필수 절 없음: $sec"
    done
    for k in supersedes superseded_by amended_by; do
      v=$(fm_value "$f" "$k")
      [ -z "$v" ] && continue
      for one in $(echo "$v" | tr ',' ' '); do
        [ -n "$(id_to_file "$one")" ] || err "참조 대상 파일이 없다: $one"
      done
      # 다중값은 amended_by에만 허용한다 — 대체는 정의상 하나다.
      if [ "$k" != amended_by ]; then
        [ "$(echo "$v" | tr ',' ' ' | wc -w | tr -d ' ')" -eq 1 ] \
          || err "$k 는 단일 값이어야 한다: $v"
      fi
    done
  done < <(adr_files)
  base=''
  [ "$legacy" -eq 0 ] || echo "check: 레거시 ${legacy}건 (adr-$cs 앞 번호) — 캐논 검사 제외"
  if [ -f "$readme" ]; then cmd_index --check || errors=$((errors + 1)); fi
  if [ "$errors" -eq 0 ]; then echo "check: OK"; else echo "check: ${errors}건 실패" >&2; exit 1; fi
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case $cmd in
  new) cmd_new "$@" ;;
  index) cmd_index "${1:-}" ;;
  check) cmd_check ;;
  *) usage ;;
esac
