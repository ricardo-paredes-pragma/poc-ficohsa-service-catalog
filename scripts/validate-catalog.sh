#!/usr/bin/env bash
# validate-catalog.sh
# Valida la sintaxis YAML de todas las entidades del catálogo y verifica
# que los campos obligatorios de Backstage estén presentes.
# Uso: bash scripts/validate-catalog.sh [ruta-catalog]
# Ejemplo: bash scripts/validate-catalog.sh catalog/

set -euo pipefail

CATALOG_DIR="${1:-catalog}"
ERRORS=0
FILES_CHECKED=0

# ─── Colores ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo ""
echo "╔══════════════════════════════════════════════════════╗"
echo "║     Backstage Catalog Validator — Ficohsa POC        ║"
echo "╚══════════════════════════════════════════════════════╝"
echo ""

# ─── Verificar dependencias ───────────────────────────────────────────────────
if ! command -v python3 &>/dev/null; then
  echo -e "${RED}✗ python3 no está instalado. Es requerido para validar YAML.${NC}"
  exit 1
fi

# ─── Validar cada archivo YAML ────────────────────────────────────────────────
while IFS= read -r -d '' file; do
  FILES_CHECKED=$((FILES_CHECKED + 1))
  filename=$(basename "$file")

  # 1. Validar sintaxis YAML
  if ! python3 -c "
import yaml, sys
try:
    with open('$file') as f:
        doc = yaml.safe_load(f)
    if doc is None:
        print('EMPTY')
        sys.exit(2)
    # Verificar campos obligatorios de Backstage
    missing = []
    for field in ['apiVersion', 'kind', 'metadata', 'spec']:
        if field not in doc:
            missing.append(field)
    if 'metadata' in doc and 'name' not in doc['metadata']:
        missing.append('metadata.name')
    if missing:
        print('MISSING:' + ','.join(missing))
        sys.exit(3)
    print('OK')
    sys.exit(0)
except yaml.YAMLError as e:
    print('YAML_ERROR:' + str(e).replace('\n',' '))
    sys.exit(1)
" 2>/dev/null | grep -q "^OK$"; then

    RESULT=$(python3 -c "
import yaml, sys
try:
    with open('$file') as f:
        doc = yaml.safe_load(f)
    if doc is None:
        print('EMPTY'); sys.exit(0)
    missing = []
    for field in ['apiVersion', 'kind', 'metadata', 'spec']:
        if field not in doc:
            missing.append(field)
    if 'metadata' in doc and 'name' not in doc['metadata']:
        missing.append('metadata.name')
    if missing:
        print('MISSING:' + ','.join(missing)); sys.exit(0)
    print('OK')
except yaml.YAMLError as e:
    print('YAML_ERROR:' + str(e).replace('\n',' '))
" 2>/dev/null)

    if [[ "$RESULT" == YAML_ERROR* ]]; then
      echo -e "  ${RED}✗ YAML inválido${NC}  →  $file"
      echo -e "    ${YELLOW}${RESULT#YAML_ERROR:}${NC}"
      ERRORS=$((ERRORS + 1))
    elif [[ "$RESULT" == MISSING* ]]; then
      echo -e "  ${RED}✗ Campos faltantes${NC}  →  $file"
      echo -e "    ${YELLOW}Falta: ${RESULT#MISSING:}${NC}"
      ERRORS=$((ERRORS + 1))
    elif [[ "$RESULT" == "EMPTY" ]]; then
      echo -e "  ${YELLOW}⚠ Archivo vacío${NC}  →  $file"
    fi
  else
    echo -e "  ${GREEN}✓${NC}  $file"
  fi

done < <(find "$CATALOG_DIR" -name "*.yaml" -print0 | sort -z)

# ─── Resumen ──────────────────────────────────────────────────────────────────
echo ""
echo "──────────────────────────────────────────────────────"
echo "  Archivos revisados : $FILES_CHECKED"

if [ "$ERRORS" -eq 0 ]; then
  echo -e "  ${GREEN}✓ Todos los archivos son válidos${NC}"
  echo "──────────────────────────────────────────────────────"
  echo ""
  exit 0
else
  echo -e "  ${RED}✗ $ERRORS archivo(s) con errores${NC}"
  echo "──────────────────────────────────────────────────────"
  echo ""
  exit 1
fi
