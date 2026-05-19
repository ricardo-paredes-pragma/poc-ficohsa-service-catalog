#!/usr/bin/env bash
# setup-backstage.sh — Genera el código fuente de Backstage con create-app
# y lo integra en este repositorio para poder construir la imagen Docker.
#
# Este script solo necesita ejecutarse UNA VEZ antes del primer `start.sh`.
# Si el código fuente ya existe (package.json de Backstage en la raíz), lo omite.
#
# Prerrequisitos:
#   - Node.js 20.x (LTS)  →  https://nodejs.org
#   - Yarn 4.x             →  corepack enable && yarn set version 4.4.1
#
# Uso: bash scripts/setup-backstage.sh [--force]
#   --force  Regenera el código fuente aunque ya exista

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="ficohsa-catalog"
FORCE=false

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
echo -e "${BOLD}║     Ficohsa Software Catalog POC — Setup Backstage   ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════╝${NC}"
echo ""

# ─── Argumentos ───────────────────────────────────────────────────────────────
for arg in "$@"; do
  case $arg in
    --force) FORCE=true ;;
    *) warn "Argumento desconocido: $arg (ignorado)" ;;
  esac
done

# ─── Paso 1: Verificar prerrequisitos ─────────────────────────────────────────
step "[ 1/4 ] Verificando prerrequisitos..."

# Node.js
if ! command -v node &>/dev/null; then
  error "Node.js no está instalado."
  echo "       Instalar desde: https://nodejs.org (versión 20 LTS recomendada)"
  echo "       O con nvm: nvm install lts/iron && nvm use lts/iron"
  exit 1
fi
NODE_VERSION=$(node --version)
NODE_MAJOR=$(echo "$NODE_VERSION" | sed 's/v\([0-9]*\).*/\1/')
if [ "$NODE_MAJOR" -lt 18 ]; then
  error "Node.js $NODE_VERSION detectado. Se requiere Node.js 18 o superior (20 LTS recomendado)."
  exit 1
fi
success "Node.js $NODE_VERSION"

# Yarn
if ! command -v yarn &>/dev/null; then
  warn "Yarn no encontrado. Intentando habilitar con corepack..."
  if command -v corepack &>/dev/null; then
    corepack enable
    success "corepack habilitado"
  else
    error "corepack no disponible. Instala Yarn manualmente: npm install -g yarn"
    exit 1
  fi
fi
success "Yarn $(yarn --version 2>/dev/null || echo 'disponible')"

# ─── Paso 2: Verificar si ya existe el código fuente ─────────────────────────
step "[ 2/4 ] Verificando estado del código fuente..."

BACKSTAGE_MARKER="$PROJECT_ROOT/backstage.json"

if [ -f "$BACKSTAGE_MARKER" ] && [ "$FORCE" = false ]; then
  success "Código fuente de Backstage ya existe en $PROJECT_ROOT"
  info "Usa --force para regenerar desde cero"
  echo ""
  echo -e "${BOLD}  Siguiente paso:${NC}"
  echo "  bash scripts/start.sh --build"
  echo ""
  exit 0
fi

if [ "$FORCE" = true ] && [ -f "$BACKSTAGE_MARKER" ]; then
  warn "--force especificado. Se sobreescribirán los archivos de Backstage."
  warn "Los archivos de la POC (catalog/, docs/, scripts/, specs/) NO serán afectados."
  echo ""
fi

# ─── Paso 3: Generar app con create-app ───────────────────────────────────────
step "[ 3/4 ] Generando código fuente de Backstage con create-app..."

info "Esto puede tardar 3-5 minutos dependiendo de la velocidad de red..."
echo ""

# Crear en directorio temporal para no contaminar el proyecto
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

# Ejecutar create-app en el directorio temporal
(
  cd "$TEMP_DIR"
  # --skip-install: no instalar dependencias aún (lo haremos en el proyecto)
  npx --yes @backstage/create-app@latest --skip-install --path "$APP_NAME" <<< "$APP_NAME"
) 2>&1 | grep -v "^$" | sed 's/^/  /'

GENERATED_DIR="$TEMP_DIR/$APP_NAME"

if [ ! -f "$GENERATED_DIR/backstage.json" ]; then
  error "create-app no generó los archivos esperados en $GENERATED_DIR"
  exit 1
fi

success "App generada en directorio temporal"

# ─── Paso 4: Integrar en el proyecto ─────────────────────────────────────────
step "[ 4/4 ] Integrando código fuente en el proyecto..."

# Archivos y carpetas a copiar desde el app generado
# Excluimos los que ya existen en nuestra POC
COPY_ITEMS=(
  "backstage.json"
  "package.json"
  "yarn.lock"
  ".yarnrc.yml"
  ".yarn"
  "packages"
  "plugins"
  "app-config.production.yaml"
)

for item in "${COPY_ITEMS[@]}"; do
  src="$GENERATED_DIR/$item"
  dst="$PROJECT_ROOT/$item"
  if [ -e "$src" ]; then
    if [ -e "$dst" ] && [ "$FORCE" = false ]; then
      info "Omitiendo $item (ya existe, usa --force para sobreescribir)"
    else
      cp -r "$src" "$dst"
      success "Copiado: $item"
    fi
  fi
done

# Actualizar app-config.yaml con la configuración de la POC
# (no sobreescribimos el nuestro, solo nos aseguramos que exista el de producción)
if [ ! -f "$PROJECT_ROOT/app-config.yaml" ]; then
  cp "$GENERATED_DIR/app-config.yaml" "$PROJECT_ROOT/app-config.yaml"
  success "Copiado: app-config.yaml (base)"
  warn "Revisa app-config.yaml — puede necesitar ajustes para la POC"
fi

# Instalar dependencias
echo ""
info "Instalando dependencias de Node.js (puede tardar varios minutos)..."
(
  cd "$PROJECT_ROOT"
  yarn install
) 2>&1 | tail -5 | sed 's/^/  /'
success "Dependencias instaladas"

# ─── Resumen ──────────────────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║     Setup completado                                 ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════╝${NC}"
echo ""
success "Código fuente de Backstage integrado en el proyecto"
echo ""
echo -e "${BOLD}  Siguiente paso — construir la imagen y levantar el ambiente:${NC}"
echo ""
echo "  bash scripts/start.sh --build"
echo ""
echo -e "${BOLD}  O si prefieres construir la imagen manualmente:${NC}"
echo ""
echo "  docker image build -f infrastructure/Dockerfile -t ficohsa-backstage:local ."
echo "  cd infrastructure && docker compose up -d"
echo ""
