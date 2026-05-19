#!/usr/bin/env bash
# stop.sh — Detiene el ambiente local de la POC Backstage Software Catalog
# Uso: bash scripts/stop.sh [--volumes]
#   --volumes  Elimina también los volúmenes persistentes (borra datos de PostgreSQL)

set -euo pipefail

# ─── Configuración ────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
INFRA_DIR="$PROJECT_ROOT/infrastructure"
COMPOSE_FILE="$INFRA_DIR/docker-compose.yml"
VOLUMES_FLAG=""

# ─── Colores ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

info()    { echo -e "  ${CYAN}ℹ${NC}  $*"; }
success() { echo -e "  ${GREEN}✓${NC}  $*"; }
warn()    { echo -e "  ${YELLOW}⚠${NC}  $*"; }
error()   { echo -e "  ${RED}✗${NC}  $*" >&2; }
step()    { echo -e "\n${BOLD}$*${NC}"; }

# ─── Banner ───────────────────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║     Ficohsa Software Catalog POC — Stop              ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════╝${NC}"
echo ""

# ─── Argumentos ───────────────────────────────────────────────────────────────
for arg in "$@"; do
  case $arg in
    --volumes) VOLUMES_FLAG="--volumes" ;;
    *) warn "Argumento desconocido: $arg (ignorado)" ;;
  esac
done

# ─── Advertencia si se eliminan volúmenes ─────────────────────────────────────
if [ -n "$VOLUMES_FLAG" ]; then
  echo -e "  ${RED}${BOLD}⚠  ADVERTENCIA: --volumes eliminará todos los datos de PostgreSQL.${NC}"
  echo -e "  ${RED}   Esta acción es irreversible.${NC}"
  echo ""
  read -r -p "  ¿Confirmas que deseas eliminar los volúmenes? [s/N] " CONFIRM
  if [[ ! "$CONFIRM" =~ ^[sS]$ ]]; then
    info "Operación cancelada. Los volúmenes no fueron eliminados."
    exit 0
  fi
fi

# ─── Verificar que Docker esté disponible ─────────────────────────────────────
step "[ 1/2 ] Verificando estado actual..."

if ! command -v docker &>/dev/null || ! docker info &>/dev/null 2>&1; then
  error "Docker no está disponible o el daemon no está corriendo."
  exit 1
fi

if [ ! -f "$COMPOSE_FILE" ]; then
  error "No se encontró $COMPOSE_FILE"
  exit 1
fi

# Mostrar estado antes de detener
echo ""
echo -e "${BOLD}  Estado actual de los servicios:${NC}"
docker compose --project-directory "$INFRA_DIR" --file "$COMPOSE_FILE" ps \
  --format "table {{.Name}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null \
  | sed 's/^/  /' || info "No hay servicios corriendo"
echo ""

# ─── Detener servicios ────────────────────────────────────────────────────────
step "[ 2/2 ] Deteniendo servicios..."

docker compose \
  --project-directory "$INFRA_DIR" \
  --file "$COMPOSE_FILE" \
  down $VOLUMES_FLAG --remove-orphans

# ─── Resumen ──────────────────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║     Ambiente detenido                                ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════╝${NC}"
echo ""

if [ -n "$VOLUMES_FLAG" ]; then
  success "Contenedores detenidos y volúmenes eliminados"
  warn "Los datos de PostgreSQL han sido borrados permanentemente"
else
  success "Contenedores detenidos — los datos de PostgreSQL se conservan"
  info "Para eliminar también los datos: bash scripts/stop.sh --volumes"
fi

echo ""
echo -e "${BOLD}  Para reiniciar el ambiente:${NC}"
echo "  bash scripts/start.sh"
echo ""
