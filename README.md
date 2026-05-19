# POC — Ficohsa Software Catalog con Backstage

Prueba de Concepto para evaluar **Backstage** de Spotify como plataforma de catálogo de software institucional en Ficohsa, modelando los activos de software (Servicios, APIs y Sistemas Legados) bajo el patrón de **API-Led Connectivity**.

---

## Objetivo

Validar que Backstage puede representar fielmente las tres capas del modelo API-Led Connectivity:

| Capa | Descripción | Tag |
|---|---|---|
| **Experience API** | Interfaces orientadas al consumidor final (apps móviles, portales web) | `experience` |
| **Process API** | Orquestación de lógica de negocio combinando múltiples System APIs | `process` |
| **System API** | Exposición directa de datos y funciones de sistemas backend y legados | `system-layer` |

---

## Estructura del Proyecto

```
poc-ficohsa-service-catalog/
├── specs/                             # Documentación del spec
│   └── backstage-software-catalog-poc/
│       ├── requirements/
│       │   └── requirements.md        # Requisitos de la POC
│       └── Tech-Design/
│           └── design.md              # Diseño técnico
├── infrastructure/                    # Configuración Docker Compose
│   ├── docker-compose.yml
│   └── .env.example
├── catalog/                           # Entidades del catálogo (YAML)
│   ├── domains/
│   ├── systems/
│   ├── components/
│   ├── apis/
│   └── resources/
├── docs/                              # Documentación técnica
│   ├── catalog-data-model.md
│   └── poc-findings.md
├── scripts/                           # Scripts de utilidad
│   └── validate-catalog.sh
├── app-config.yaml                    # Configuración de Backstage
├── .env.example                       # Variables de entorno de ejemplo
├── .gitignore
└── README.md
```

---

## Prerrequisitos

| Herramienta | Versión mínima | Notas |
|---|---|---|
| Node.js | 22.x o 24.x | Requerido para instalar dependencias y ejecutar Backstage localmente |
| Yarn | 4.4.1 | Incluido en el repo vía `.yarn/releases/` — no requiere instalación global |
| Docker | 24.x | Para levantar el ambiente en contenedores |
| Docker Compose | 2.x (`docker compose`) | Incluido en Docker Desktop o como plugin |

> **Nota sobre Yarn:** Este proyecto usa [Yarn Berry (v4)](https://yarnpkg.com) con la estrategia `node-modules`. El binario está versionado en `.yarn/releases/yarn-4.4.1.cjs`, por lo que no es necesario instalarlo globalmente. Solo necesitas tener `node` disponible en tu PATH.

---

## Instalación de Dependencias

Antes de levantar el ambiente o ejecutar cualquier script, instala las dependencias del proyecto con Yarn:

```bash
# 1. Clonar el repositorio
git clone <url-del-repo>
cd poc-ficohsa-service-catalog

# 2. Instalar dependencias (usa el Yarn incluido en el repo)
yarn install
```

Esto descarga todos los paquetes de Node.js necesarios para Backstage (frontend y backend) en la carpeta `node_modules/`. Solo es necesario ejecutarlo la primera vez o cuando cambien las dependencias en `package.json`.

---

## Levantar el Ambiente Local

```bash
# 1. Copiar y configurar las variables de entorno
cp infrastructure/.env.example infrastructure/.env
# Edita infrastructure/.env y define al menos POSTGRES_PASSWORD

# 2. Iniciar el ambiente (construye la imagen, levanta servicios, muestra progreso y endpoints)
bash scripts/start.sh --build
```

El script `start.sh` se encarga de todo: verifica dependencias, valida las entidades del catálogo, construye la imagen Docker si es necesario, levanta los contenedores y espera a que Backstage esté listo antes de mostrar los endpoints.

> Si el puerto `7007` ya está en uso, cambia `BACKSTAGE_PORT` en `infrastructure/.env` antes de ejecutar el script.

---

## Servicios Docker Compose

| Servicio | Imagen | Puerto |
|---|---|---|
| `backstage` | `ficohsa-backstage:local` (build local) | `7007` (configurable) |
| `postgres` | `postgres:15-alpine` | interno (no expuesto) |

Los datos de PostgreSQL se persisten en el volumen `pgdata` y sobreviven reinicios del contenedor.

---

## Entidades de Ejemplo

La POC incluye un conjunto de entidades que cubren las tres capas del modelo API-Led Connectivity:

- **1 Domain** — `ficohsa-banking`
- **3 Systems** — uno por capa (Experience, Process, System API)
- **3 Components** — servicios representativos de cada capa (incluye un sistema legado)
- **3 APIs** — definiciones OpenAPI 3.0 para cada capa
- **1 Resource** — base de datos PostgreSQL

---

## Documentación

| Documento | Descripción |
|---|---|
| `specs/backstage-software-catalog-poc/requirements/requirements.md` | Requisitos funcionales de la POC |
| `specs/backstage-software-catalog-poc/Tech-Design/design.md` | Diseño técnico, modelo de datos y arquitectura |
| `docs/catalog-data-model.md` | Modelo de entidades Backstage y mapeo API-Led |
| `docs/poc-findings.md` | Hallazgos, limitaciones y recomendaciones |

---

## Variables de Entorno

Ver `infrastructure/.env.example` para la lista completa con descripciones. Las variables principales son:

| Variable | Descripción | Default |
|---|---|---|
| `BACKSTAGE_PORT` | Puerto del host para Backstage | `7007` |
| `POSTGRES_USER` | Usuario de PostgreSQL | `backstage` |
| `POSTGRES_PASSWORD` | Contraseña de PostgreSQL | — |
| `POSTGRES_DB` | Nombre de la base de datos | `backstage_catalog` |

---

## Detener el Ambiente

```bash
bash scripts/stop.sh            # detiene los contenedores, conserva los datos
bash scripts/stop.sh --volumes  # detiene y elimina los volúmenes (borra datos de PostgreSQL)
```
