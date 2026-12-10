#!/usr/bin/env bash
# Roda todos os testes headless. Uso: tests/rodar_testes.sh [caminho do godot] [pasta do projeto ou executável exportado]
# Ex.: tests/rodar_testes.sh godot .            (projeto)
#      tests/rodar_testes.sh ./ShinobiWorld.x86_64 --exportado
set -u
GODOT="${1:-godot}"
# Pasta user:// isolada por execução, para não misturar fichas de outras cópias do projeto.
export XDG_DATA_HOME="${XDG_DATA_HOME:-$(mktemp -d)}"
MODE="${2:-.}"
if [ "$MODE" = "--exportado" ]; then RUN=("$GODOT" --headless); else RUN=("$GODOT" --headless --path "$MODE"); fi
fail=0
for t in res://tests/test_m1.tscn res://tests/test_kit.tscn res://tests/test_duel.tscn res://tests/test_academy.tscn; do
  echo "== $t"; "${RUN[@]}" "$t" 2>&1 | grep -E "OK|FALHA|RESULTADO|SCRIPT ERROR" || true
  [ "${PIPESTATUS[0]}" = 0 ] || fail=1
done
for ph in jogar conferir conferir; do
  echo "== processo separado: $ph"
  "${RUN[@]}" res://tests/test_process.tscn -- --save=user://teste_processo.json --phase=$ph 2>&1 | grep -E "OK|FALHA|RESULTADO|SCRIPT ERROR" || true
  [ "${PIPESTATUS[0]}" = 0 ] || fail=1
done
for ph in genin conferir_genin conferir_genin; do
  echo "== processo separado (Academia): $ph"
  "${RUN[@]}" res://tests/test_process.tscn -- --save=user://teste_processo_genin.json --phase=$ph 2>&1 | grep -E "OK|FALHA|RESULTADO|SCRIPT ERROR" || true
  [ "${PIPESTATUS[0]}" = 0 ] || fail=1
done
[ $fail = 0 ] && echo "TODOS OS TESTES PASSARAM" || echo "HOUVE FALHAS"
exit $fail
