#!/usr/bin/env bash
# start.sh — Inicia el ambiente local de la POC Backstage Software Catalog
# Uso: bash scripts/start.sh [--build]
#   --build  Fuerza rebuild de las imágenes antes de iniciar

set -euo pipefail

# ─── Configuración ────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
INFRA_DIR="$PROJECT_ROOT/infrastructure"
ENV_FILE="$INFRA_DIR/.env"
ENV_EXAMPLE="$INFRA_DIR/.env.example"
COMPOSE_FILE="$INFRA_DIR/docker-compose.yml"
BUILD_FLAG=""
BACKSTAGE_TIMEOUT=120   # segundos máximos esperando a Backstage

# ─── Colores ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# ─── Helpers ──────────────────────────────────────────────────────────────────
info()    { echo -e "  ${CYAN}ℹ${NC}  $*"; }
success() { echo -e "  ${GREEN}✓${NC}  $*"; }
warn()    { echo -e "  ${YELLOW}⚠${NC}  $*"; }
error()   { echo -e "  ${RED}✗${NC}  $*" >&2; }
step()    { echo -e "\n${BOLD}$*${NC}"; }
divider() { echo "  ──────────────────────────────────────────────────"; }

# ─── Banner ───────────────────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║     Ficohsa Software Catalog POC — Start             ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════╝${NC}"
echo ""

# ─── Argumentos ───────────────────────────────────────────────────────────────
for arg in "$@"; do
  case $arg in
    --build) BUILD_FLAG="--build" ;;
    *) warn "Argumento desconocido: $arg (ignorado)" ;;
  esac
done

# ─── Paso 1: Verificar dependencias ───────────────────────────────────────────
step "[ 1/5 ] Verificando dependencias..."

if ! command -v docker &>/dev/null; then
  error "Docker no está instalado o no está en el PATH."
  echo "       Instalar desde: https://docs.docker.com/get-docker/"
  exit 1
fi
success "Docker $(docker --version | awk '{print $3}' | tr -d ',')"

if ! docker compose version &>/dev/null; then
  error "Docker Compose v2 no está disponible. Actualiza Docker Desktop o instala el plugin."
  exit 1
fi
success "Docker Compose $(docker compose version --short)"

if ! docker info &>/dev/null 2>&1; then
  error "El daemon de Docker no está corriendo. Inicia Docker Desktop o el servicio dockerd."
  exit 1
fi
success "Docker daemon activo"

# ─── Paso 2: Verificar archivo .env ───────────────────────────────────────────
step "[ 2/6 ] Verificando configuración..."

if [ ! -f "$ENV_FILE" ]; then
  warn "No se encontró $ENV_FILE"
  if [ -f "$ENV_EXAMPLE" ]; then
    info "Copiando .env.example → .env (revisa las credenciales antes de producción)"
    cp "$ENV_EXAMPLE" "$ENV_FILE"
    success ".env creado desde .env.example"
  else
    error "Tampoco existe .env.example. El ambiente no puede iniciar sin variables de entorno."
    exit 1
  fi
else
  success ".env encontrado en $ENV_FILE"
fi

# Leer BACKSTAGE_PORT del .env (con fallback a 7007)
BACKSTAGE_PORT=$(grep -E '^BACKSTAGE_PORT=' "$ENV_FILE" | cut -d'=' -f2 | tr -d ' ' || echo "7007")
BACKSTAGE_PORT="${BACKSTAGE_PORT:-7007}"

# ─── Paso 2b: Verificar código fuente de Backstage ───────────────────────────
if [ ! -f "$PROJECT_ROOT/backstage.json" ]; then
  echo ""
  error "No se encontró el código fuente de Backstage (backstage.json ausente)."
  echo ""
  echo "  El código fuente de Backstage debe generarse antes del primer build."
  echo "  Ejecuta primero:"
  echo ""
  echo -e "  ${CYAN}bash scripts/setup-backstage.sh${NC}"
  echo ""
  exit 1
fi
success "Código fuente de Backstage presente"

# ─── Paso 3: Validar entidades del catálogo ───────────────────────────────────
step "[ 3/6 ] Validando entidades del catálogo..."

CATALOG_DIR="$PROJECT_ROOT/catalog"
if [ -d "$CATALOG_DIR" ] && command -v python3 &>/dev/null; then
  YAML_ERRORS=0
  YAML_COUNT=0
  while IFS= read -r -d '' file; do
    YAML_COUNT=$((YAML_COUNT + 1))
    RESULT=$(python3 -c "
import yaml, sys
try:
    with open('$file') as f:
        doc = yaml.safe_load(f)
    if not doc:
        print('EMPTY'); sys.exit(0)
    missing = [f for f in ['apiVersion','kind','metadata','spec'] if f not in doc]
    if 'metadata' in doc and 'name' not in doc.get('metadata', {}):
        missing.append('metadata.name')
    print('MISSING:' + ','.join(missing) if missing else 'OK')
except yaml.YAMLError as e:
    print('ERROR:' + str(e).replace(chr(10),' '))
" 2>/dev/null)
    if [[ "$RESULT" != "OK" && "$RESULT" != "EMPTY" ]]; then
      error "$(basename "$file"): $RESULT"
      YAML_ERRORS=$((YAML_ERRORS + 1))
    fi
  done < <(find "$CATALOG_DIR" -name "*.yaml" -print0 | sort -z)

  if [ "$YAML_ERRORS" -gt 0 ]; then
    error "$YAML_ERRORS archivo(s) del catálogo con errores. Corrige antes de continuar."
    echo "       Ejecuta: bash scripts/validate-catalog.sh"
    exit 1
  fi
  success "$YAML_COUNT entidades del catálogo validadas"
else
  warn "Directorio catalog/ no encontrado o python3 no disponible — omitiendo validación"
fi

# ─── Paso 4: Iniciar servicios ────────────────────────────────────────────────
step "[ 4/6 ] Iniciando servicios Docker Compose..."
divider

info "Proyecto : $PROJECT_ROOT"
info "Compose  : $COMPOSE_FILE"
info "Env file : $ENV_FILE"
divider

# Levantar servicios (DOCKER_BUILDKIT=0 evita errores de cache remoto en BuildKit)
DOCKER_BUILDKIT=0 docker compose \
  --project-directory "$INFRA_DIR" \
  --file "$COMPOSE_FILE" \
  up --detach --remove-orphans $BUILD_FLAG

echo ""

# ─── Paso 5: Esperar a que los servicios estén listos ─────────────────────────
step "[ 5/6 ] Esperando que los servicios estén listos..."

# Esperar PostgreSQL
info "Esperando PostgreSQL (healthcheck)..."
ELAPSED=0
INTERVAL=3
while true; do
  STATUS=$(docker compose --project-directory "$INFRA_DIR" --file "$COMPOSE_FILE" \
    ps --format json postgres 2>/dev/null | python3 -c "
import sys, json
try:
    data = sys.stdin.read().strip()
    # docker compose ps --format json puede devolver líneas JSON o array
    lines = [l for l in data.splitlines() if l.strip()]
    for line in lines:
        obj = json.loads(line)
        print(obj.get('Health', obj.get('Status', 'unknown')))
        break
except:
    print('unknown')
" 2>/dev/null || echo "unknown")

  if [[ "$STATUS" == "healthy" ]]; then
    success "PostgreSQL listo"
    break
  fi

  if [ "$ELAPSED" -ge 60 ]; then
    error "PostgreSQL no alcanzó estado healthy en 60s"
    echo "       Revisa los logs: docker compose -f $COMPOSE_FILE logs postgres"
    exit 1
  fi

  printf "  ${YELLOW}…${NC}  PostgreSQL: %-12s (${ELAPSED}s)\r" "$STATUS"
  sleep "$INTERVAL"
  ELAPSED=$((ELAPSED + INTERVAL))
done

# Esperar Backstage
info "Esperando Backstage en http://localhost:${BACKSTAGE_PORT}/healthcheck ..."
ELAPSED=0
while true; do
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
    "http://localhost:${BACKSTAGE_PORT}/healthcheck" 2>/dev/null || echo "000")

  if [[ "$HTTP_CODE" == "200" ]]; then
    success "Backstage listo (HTTP $HTTP_CODE)"
    break
  fi

  if [ "$ELAPSED" -ge "$BACKSTAGE_TIMEOUT" ]; then
    warn "Backstage no respondió HTTP 200 en ${BACKSTAGE_TIMEOUT}s (último código: $HTTP_CODE)"
    warn "Puede que aún esté iniciando. Revisa: docker compose -f $COMPOSE_FILE logs backstage"
    break
  fi

  printf "  ${YELLOW}…${NC}  Backstage: HTTP %-5s (${ELAPSED}s / ${BACKSTAGE_TIMEOUT}s)\r" "$HTTP_CODE"
  sleep 5
  ELAPSED=$((ELAPSED + 5))
done

# ─── Resumen final ────────────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║     Ambiente iniciado correctamente                  ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════╝${NC}"
echo ""

# Estado de contenedores
echo -e "${BOLD}  Servicios:${NC}"
docker compose --project-directory "$INFRA_DIR" --file "$COMPOSE_FILE" ps \
  --format "table {{.Name}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null \
  | sed 's/^/  /'

echo ""
echo -e "${BOLD}  Endpoints:${NC}"
echo -e "  ${GREEN}●${NC}  Backstage UI       →  ${CYAN}http://localhost:${BACKSTAGE_PORT}${NC}"
echo -e "  ${GREEN}●${NC}  Backstage API      →  ${CYAN}http://localhost:${BACKSTAGE_PORT}/api/catalog/entities${NC}"
echo -e "  ${GREEN}●${NC}  Health check       →  ${CYAN}http://localhost:${BACKSTAGE_PORT}/healthcheck${NC}"
echo -e "  ${YELLOW}●${NC}  PostgreSQL         →  interno (no expuesto al host)"
echo ""
echo -e "${BOLD}  Comandos útiles:${NC}"
echo "  Ver logs Backstage  →  docker compose -f $COMPOSE_FILE logs -f backstage"
echo "  Ver logs Postgres   →  docker compose -f $COMPOSE_FILE logs -f postgres"
echo "  Detener ambiente    →  bash scripts/stop.sh"
echo ""
