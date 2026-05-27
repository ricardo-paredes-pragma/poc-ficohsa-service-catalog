# Design Document — Backstage Software Catalog POC (Ficohsa)

## Overview

Esta POC implementa un catálogo de software institucional usando **Backstage** de Spotify como plataforma IDP (Internal Developer Portal). El objetivo es validar que Backstage puede representar fielmente el modelo **API-Led Connectivity** de Ficohsa (capas Experience, Process y System API) en un ambiente local reproducible con Docker Compose.

### Alcance del diseño

- Ambiente local con Docker Compose (Backstage + PostgreSQL)
- Estructura de carpetas del proyecto POC
- Modelo de datos de entidades Backstage y su mapeo al modelo API-Led Connectivity
- Entidades de ejemplo (`catalog-info.yaml`) para las tres capas
- Documentación de hallazgos y proceso

### Decisiones de diseño clave

| Decisión | Elección | Justificación |
|---|---|---|
| Base de datos | PostgreSQL | Persistencia real; SQLite es solo para demos efímeros |
| Imagen Backstage | Build local multi-stage (Node 22) | Control total sobre versiones y plugins; imagen oficial no incluye plugins de comunidad |
| Versión de Node | 22.x (LTS) | Alineado con `engines.node` del `package.json`; el `yarn.lock` se genera con esta versión y `--immutable` falla si hay discrepancia |
| Gestor de paquetes | Yarn Berry 4.4.1 (versionado en repo) | Reproducibilidad; no requiere instalación global; binario en `.yarn/releases/` |
| Configuración sensible | Archivo `.env` + `env_file` en Compose | Separa secretos del código fuente |
| Identificación de capa API-Led | Anotación `api-led-layer` + tag por capa | Permite filtrado y visualización en el catálogo |
| Formato de API | OpenAPI 3.0 (YAML inline) | Estándar de la industria; soportado nativamente por Backstage |
| Frontend System | Nuevo sistema declarativo (`createApp({ features })`) | Arquitectura recomendada desde Backstage v1.31; plugins se registran como features |
| Plugin Tech Insights | `@backstage-community/plugin-tech-insights` | El paquete oficial `@backstage/plugin-tech-insights` usa API legacy incompatible con el nuevo Frontend System; el paquete de comunidad expone `/alpha` |
| Autenticación local | Guest provider con `dangerouslyAllowOutsideDevelopment: true` | Acceso sin credenciales para POC; requiere declaración explícita en `app-config.yaml` para registrar el endpoint `/api/auth/guest/refresh` |

---

## Architecture

### Diagrama de arquitectura del ambiente local

```mermaid
graph TB
    subgraph "Host (localhost)"
        Browser["Navegador\nhttp://localhost:7007"]
        EnvFile[".env\n(secretos)"]
        AppConfig["app-config.yaml\n(configuración)"]
        CatalogDir["catalog/\n(entidades YAML)"]
    end

    subgraph "Docker Compose Network: backstage-net"
        subgraph "backstage (puerto 7007)"
            BS_App["Backstage App\n(Node.js 22)"]
            BS_Catalog["Software Catalog\n(plugin)"]
            BS_TechDocs["TechDocs\n(plugin)"]
            BS_ApiDocs["API Docs\n(plugin)"]
            BS_TechInsights["Tech Insights\n(@backstage-community)"]
        end

        subgraph "postgres (puerto 5432)"
            PG["PostgreSQL 15\n(base de datos)"]
            PG_Vol[("pgdata\n(volumen persistente)")]
        end
    end

    Browser -->|HTTP| BS_App
    BS_App --> BS_Catalog
    BS_App --> BS_TechDocs
    BS_App --> BS_ApiDocs
    BS_App --> BS_TechInsights
    BS_Catalog -->|SQL| PG
    BS_TechInsights -->|SQL| PG
    PG --- PG_Vol
    EnvFile -.->|env_file| BS_App
    EnvFile -.->|env_file| PG
    AppConfig -.->|volumen ro| BS_App
    CatalogDir -.->|volumen ro| BS_App
```

### Flujo de carga de entidades

```mermaid
sequenceDiagram
    participant Dev as Desarrollador
    participant DC as Docker Compose
    participant BS as Backstage
    participant PG as PostgreSQL
    participant FS as catalog/ (filesystem)

    Dev->>DC: docker compose up
    DC->>PG: inicia contenedor postgres
    DC->>BS: inicia contenedor backstage
    BS->>PG: espera healthcheck (pg_isready)
    BS->>FS: lee catalog-info.yaml (volumen montado)
    BS->>BS: procesa y valida entidades
    BS->>PG: persiste entidades en DB
    Dev->>BS: abre http://localhost:7007
    BS-->>Dev: muestra catálogo con entidades
```

---

## Components and Interfaces

### Servicios Docker Compose

#### Servicio `backstage`

| Propiedad | Valor |
|---|---|
| Imagen | Build local multi-stage (`ficohsa-backstage:local`) |
| Base | `node:22-bookworm-slim` (3 stages: packages, build, runtime) |
| Puerto expuesto | `${BACKSTAGE_PORT:-7007}:7007` |
| Healthcheck | `GET /healthcheck` → HTTP 200 |
| Dependencia | `postgres` (condition: service_healthy) |
| Volúmenes | `../app-config.yaml:/app/app-config.yaml:ro`, `../catalog:/catalog:ro` |
| Variables de entorno | Leídas desde `.env` vía `env_file` |

#### Servicio `postgres`

| Propiedad | Valor |
|---|---|
| Imagen | `postgres:15-alpine` |
| Puerto interno | `5432` (no expuesto al host por defecto) |
| Healthcheck | `pg_isready -U ${POSTGRES_USER}` |
| Volumen | `pgdata:/var/lib/postgresql/data` |
| Variables de entorno | `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB` |

### Configuración `app-config.yaml`

Secciones clave del archivo de configuración de Backstage:

```yaml
app:
  title: Ficohsa Software Catalog
  baseUrl: http://localhost:${BACKSTAGE_PORT:-7007}

backend:
  baseUrl: http://localhost:${BACKSTAGE_PORT:-7007}
  database:
    client: pg
    connection:
      host: ${POSTGRES_HOST}
      port: ${POSTGRES_PORT}
      user: ${POSTGRES_USER}
      password: ${POSTGRES_PASSWORD}
      database: ${POSTGRES_DB}

catalog:
  locations:
    - type: file
      target: /catalog/domains/ficohsa-domain.yaml
    - type: file
      target: /catalog/systems/experience-system.yaml
    - type: file
      target: /catalog/systems/process-system.yaml
    - type: file
      target: /catalog/systems/system-api-system.yaml
    - type: file
      target: /catalog/components/mobile-bff-component.yaml
    - type: file
      target: /catalog/components/customer-process-component.yaml
    - type: file
      target: /catalog/components/core-banking-component.yaml
    - type: file
      target: /catalog/apis/mobile-experience-api.yaml
    - type: file
      target: /catalog/apis/customer-process-api.yaml
    - type: file
      target: /catalog/apis/core-banking-system-api.yaml
    - type: file
      target: /catalog/resources/postgres-db-resource.yaml
```

### Plugins instalados y configuración

#### Registro de plugins en el Frontend (`packages/app/src/App.tsx`)

El frontend usa el nuevo **Frontend System** de Backstage (disponible desde v1.31). Los plugins se registran como `features` en `createApp`:

```typescript
import { createApp } from '@backstage/frontend-defaults';
import apiDocsPlugin from '@backstage/plugin-api-docs/alpha';
import catalogPlugin from '@backstage/plugin-catalog/alpha';
import notificationsPlugin from '@backstage/plugin-notifications/alpha';
import signalsPlugin from '@backstage/plugin-signals/alpha';
import techDocsPlugin from '@backstage/plugin-techdocs/alpha';
import techInsightsPlugin from '@backstage-community/plugin-tech-insights/alpha';
import { navModule } from './modules/nav';

export default createApp({
  features: [
    catalogPlugin,
    apiDocsPlugin,
    techDocsPlugin,
    techInsightsPlugin,
    notificationsPlugin,
    signalsPlugin,
    navModule,
  ],
});
```

> **Nota:** `@backstage/plugin-tech-insights` (paquete oficial) usa la API legacy y no expone el entry point `/alpha`. Se usa `@backstage-community/plugin-tech-insights` que sí es compatible con el nuevo Frontend System.

#### Registro de plugins en el Backend (`packages/backend/src/index.ts`)

```typescript
// techdocs
backend.add(import('@backstage/plugin-techdocs-backend'));

// tech insights
backend.add(import('@backstage-community/plugin-tech-insights-backend'));
backend.add(import('@backstage-community/plugin-tech-insights-backend-module-jsonfc'));
```

#### Configuración de Tech Insights en `app-config.yaml`

```yaml
techInsights:
  factRetrievers:
    entityOwnershipFactRetriever:
      cadence: '*/15 * * * *'
      lifecycle: { timeToLive: { weeks: 2 } }
    entityMetadataFactRetriever:
      cadence: '*/15 * * * *'
      lifecycle: { timeToLive: { weeks: 2 } }
    techdocsFactRetriever:
      cadence: '*/15 * * * *'
      lifecycle: { timeToLive: { weeks: 2 } }
```

#### Tabla de plugins activos

| Plugin | Paquete | Tipo | Funcionalidad |
|---|---|---|---|
| Software Catalog | `@backstage/plugin-catalog` | Frontend + Backend | Catálogo central de entidades |
| API Docs | `@backstage/plugin-api-docs` | Frontend | Renderiza OpenAPI/AsyncAPI en entity page |
| TechDocs | `@backstage/plugin-techdocs` | Frontend + Backend | Documentación Markdown desde repos |
| Tech Insights | `@backstage-community/plugin-tech-insights` | Frontend + Backend | Scorecards de madurez por entidad |
| Notifications | `@backstage/plugin-notifications` | Frontend + Backend | Notificaciones en la UI |
| Signals | `@backstage/plugin-signals` | Frontend + Backend | Transporte de eventos en tiempo real |
| Search | `@backstage/plugin-search` | Frontend + Backend | Búsqueda full-text del catálogo |
| Kubernetes | `@backstage/plugin-kubernetes` | Frontend + Backend | Estado de recursos K8s por componente |

---

### Configuración de Autenticación

Para el ambiente local de la POC se usa el **Guest Provider** de Backstage. Requiere declaración explícita en `app-config.yaml` — sin esta configuración el backend no registra el endpoint `/api/auth/guest/refresh` y el login falla con HTTP 404:

```yaml
auth:
  providers:
    guest:
      dangerouslyAllowOutsideDevelopment: true
```

> En producción esta configuración debe reemplazarse por un proveedor real (GitHub OAuth, Microsoft Entra ID, Okta, etc.).

---

## Data Models

Backstage define un sistema de entidades basado en el modelo de Kubernetes (apiVersion + kind + metadata + spec). Las entidades se relacionan entre sí mediante el campo `spec.relations` (generado automáticamente) y declaraciones en `spec`.

#### Estructura base de toda entidad

```yaml
apiVersion: backstage.io/v1alpha1   # o v1beta1
kind: <Component|API|System|Domain|Resource>
metadata:
  name: <identificador-kebab-case>          # obligatorio, único por kind+namespace
  namespace: default                         # opcional, default si se omite
  description: <descripción>                # opcional
  tags:                                      # opcional, lista de strings lowercase
    - api-led
    - <experience|process|system-layer>
  annotations:                              # opcional, pares clave-valor
    api-led-layer: <experience|process|system>
    backstage.io/techdocs-ref: dir:.
spec:
  owner: <group o user>                     # obligatorio en la mayoría de kinds
  # campos adicionales según el kind
```

#### Entidad: Domain

Agrupa Systems relacionados bajo un dominio de negocio.

```yaml
apiVersion: backstage.io/v1alpha1
kind: Domain
metadata:
  name: ficohsa-banking
  description: Dominio bancario de Ficohsa
  tags: [api-led]
spec:
  owner: group:platform-team
```

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único del dominio |
| `spec.owner` | Sí | Equipo responsable |
| `metadata.description` | No | Descripción del dominio |
| `metadata.tags` | No | Etiquetas para filtrado |

#### Entidad: System

Agrupa Components y APIs que forman una capacidad de negocio. Cada capa API-Led tiene su propio System.

```yaml
apiVersion: backstage.io/v1alpha1
kind: System
metadata:
  name: experience-layer
  description: Capa Experience API — interfaces orientadas al consumidor final
  tags: [api-led, experience]
  annotations:
    api-led-layer: experience
spec:
  owner: group:platform-team
  domain: ficohsa-banking
```

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único del sistema |
| `spec.owner` | Sí | Equipo responsable |
| `spec.domain` | No | Domain al que pertenece (genera relación `partOf`) |
| `metadata.annotations.api-led-layer` | No (convención POC) | Identifica la capa API-Led |

#### Entidad: Component

Representa una pieza de software (servicio, librería, sitio web, pipeline de datos).

```yaml
apiVersion: backstage.io/v1alpha1
kind: Component
metadata:
  name: mobile-bff
  description: Backend for Frontend para la app móvil de Ficohsa
  tags: [api-led, experience]
  annotations:
    api-led-layer: experience
    backstage.io/techdocs-ref: dir:.
spec:
  type: service
  lifecycle: experimental
  owner: group:mobile-team
  system: experience-layer
  providesApis:
    - mobile-experience-api
  consumesApis:
    - customer-process-api
  dependsOn:
    - resource:postgres-ficohsa-db
```

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único |
| `spec.type` | Sí | `service`, `library`, `website`, `documentation` |
| `spec.lifecycle` | Sí | `experimental`, `production`, `deprecated` |
| `spec.owner` | Sí | Equipo responsable |
| `spec.system` | No | System al que pertenece (genera `partOf`) |
| `spec.providesApis` | No | Lista de APIs que expone (genera `providesApi`) |
| `spec.consumesApis` | No | Lista de APIs que consume (genera `consumesApi`) |
| `spec.dependsOn` | No | Recursos o componentes de los que depende |

#### Entidad: API

Representa una interfaz de programación expuesta por un Component.

```yaml
apiVersion: backstage.io/v1alpha1
kind: API
metadata:
  name: mobile-experience-api
  description: API Experience para la app móvil — expone productos y cuentas
  tags: [api-led, experience]
  annotations:
    api-led-layer: experience
spec:
  type: openapi
  lifecycle: experimental
  owner: group:mobile-team
  system: experience-layer
  definition: |
    openapi: "3.0.0"
    info:
      title: Mobile Experience API
      version: "1.0.0"
    paths:
      /accounts:
        get:
          summary: Obtiene cuentas del cliente
          responses:
            '200':
              description: Lista de cuentas
```

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único |
| `spec.type` | Sí | `openapi`, `asyncapi`, `graphql`, `grpc` |
| `spec.lifecycle` | Sí | Estado del ciclo de vida |
| `spec.owner` | Sí | Equipo responsable |
| `spec.definition` | Sí | Definición inline o referencia a archivo |
| `spec.system` | No | System al que pertenece |

#### Entidad: Resource

Representa infraestructura o recursos externos consumidos por Components.

```yaml
apiVersion: backstage.io/v1alpha1
kind: Resource
metadata:
  name: postgres-ficohsa-db
  description: Base de datos PostgreSQL del ambiente local de la POC
  tags: [api-led, system-layer]
spec:
  type: database
  owner: group:platform-team
  system: system-api-layer
```

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único |
| `spec.type` | Sí | `database`, `s3-bucket`, `message-queue`, etc. |
| `spec.owner` | Sí | Equipo responsable |
| `spec.system` | No | System al que pertenece |

### Mapeo API-Led Connectivity → Entidades Backstage

```mermaid
graph TD
    subgraph "Domain: ficohsa-banking"
        subgraph "System: experience-layer [tag: experience]"
            C1["Component: mobile-bff\n(type: service)"]
            A1["API: mobile-experience-api\n(type: openapi)"]
        end

        subgraph "System: process-layer [tag: process]"
            C2["Component: customer-process-svc\n(type: service)"]
            A2["API: customer-process-api\n(type: openapi)"]
        end

        subgraph "System: system-api-layer [tag: system-layer]"
            C3["Component: core-banking-adapter\n(type: service, legacy)"]
            A3["API: core-banking-system-api\n(type: openapi)"]
            R1["Resource: postgres-ficohsa-db\n(type: database)"]
        end
    end

    C1 -->|providesApi| A1
    C1 -->|consumesApi| A2
    C2 -->|providesApi| A2
    C2 -->|consumesApi| A3
    C3 -->|providesApi| A3
    C3 -->|dependsOn| R1
```

### Tabla de mapeo de capas

| Capa API-Led | System Backstage | Tag | Anotación `api-led-layer` | Tipo de Component |
|---|---|---|---|---|
| Experience API | `experience-layer` | `experience` | `experience` | `service` (BFF, portal web) |
| Process API | `process-layer` | `process` | `process` | `service` (orquestador) |
| System API | `system-api-layer` | `system-layer` | `system` | `service` (adaptador/legacy) |

### Relaciones entre entidades

| Relación | Dirección | Declarada en | Descripción |
|---|---|---|---|
| `partOf` / `hasPart` | Component → System | `spec.system` del Component | El componente pertenece al sistema |
| `partOf` / `hasPart` | System → Domain | `spec.domain` del System | El sistema pertenece al dominio |
| `providesApi` / `apiProvidedBy` | Component → API | `spec.providesApis` del Component | El componente expone la API |
| `consumesApi` / `apiConsumedBy` | Component → API | `spec.consumesApis` del Component | El componente consume la API |
| `dependsOn` / `dependencyOf` | Component → Resource | `spec.dependsOn` del Component | El componente depende del recurso |
| `ownedBy` / `ownerOf` | Entidad → Group/User | `spec.owner` de la entidad | Propiedad del equipo |

---

## Estructura de Carpetas del Proyecto

```
poc-ficohsa-service-catalog/
├── specs/                             # Documentación del spec (requisitos y diseño)
│   └── backstage-software-catalog-poc/
│       ├── requirements/
│       │   └── requirements.md        # Documento de requisitos
│       └── Tech-Design/
│           └── design.md              # Este documento de diseño técnico
├── infrastructure/                    # Configuración Docker Compose
│   ├── docker-compose.yml
│   └── .env.example
├── catalog/                           # Entidades del catálogo (catalog-info.yaml)
│   ├── domains/
│   │   └── ficohsa-domain.yaml
│   ├── systems/
│   │   ├── experience-system.yaml
│   │   ├── process-system.yaml
│   │   └── system-api-system.yaml
│   ├── components/
│   │   ├── mobile-bff-component.yaml
│   │   ├── customer-process-component.yaml
│   │   └── core-banking-component.yaml
│   ├── apis/
│   │   ├── mobile-experience-api.yaml
│   │   ├── customer-process-api.yaml
│   │   └── core-banking-system-api.yaml
│   └── resources/
│       └── postgres-db-resource.yaml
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

## Error Handling

### Errores de inicio del ambiente

| Escenario | Comportamiento esperado | Mecanismo |
|---|---|---|
| PostgreSQL no disponible al iniciar Backstage | Backstage reintenta la conexión hasta que PostgreSQL esté healthy | `depends_on: condition: service_healthy` en Docker Compose |
| Puerto 7007 ocupado en el host | El usuario cambia `BACKSTAGE_PORT` en `.env` | Documentado en README; variable con valor por defecto `7007` |
| Credenciales incorrectas en `.env` | Backstage falla al conectar a PostgreSQL con error claro en logs | Validación de conexión al inicio; logs visibles con `docker compose logs backstage` |
| Archivo `app-config.yaml` ausente | Backstage usa configuración por defecto (sin catálogo personalizado) | El volumen es opcional; se documenta como prerrequisito |
| Discrepancia de versión Node entre host y Dockerfile | `yarn install --immutable` falla con código 1 | El Dockerfile debe usar la misma versión de Node que el host; definida en `engines.node` del `package.json` |
| Permisos en `/app/node_modules` dentro del contenedor | `EACCES: permission denied, mkdir '/app/node_modules'` | `WORKDIR /app` + `RUN chown node:node /app` deben ejecutarse como root **antes** de `USER node` |
| `yarn tsc` en Dockerfile sin `tsconfig.json` raíz | Falla con código 1; Backstage no usa `tsconfig.json` raíz convencional | Usar `yarn --cwd packages/backend build` en lugar de `yarn tsc`; el `backstage-cli` maneja TypeScript internamente |
| Guest provider sin configuración en `app-config.yaml` | `/api/auth/guest/refresh` devuelve HTTP 404; login falla | Agregar `auth.providers.guest.dangerouslyAllowOutsideDevelopment: true` en `app-config.yaml` |
| Plugin `@backstage/plugin-tech-insights` incompatible con nuevo Frontend System | Error de import al usar `/alpha`; el paquete no expone ese entry point | Usar `@backstage-community/plugin-tech-insights` que sí es compatible |
| `No implementation available for apiRef{plugin.notifications.service}` | Error en UI al cargar el catálogo | Registrar `notificationsPlugin` y `signalsPlugin` en `App.tsx` como features |

### Errores de carga de entidades del catálogo

| Escenario | Comportamiento esperado | Mecanismo |
|---|---|---|
| Referencia no resuelta (unresolved reference) | Backstage muestra advertencia en la UI y en logs; la entidad se carga parcialmente | Validador del catálogo integrado en Backstage |
| YAML malformado en `catalog-info.yaml` | Backstage rechaza la entidad y reporta el error en logs | Parser YAML de Backstage con mensajes de error descriptivos |
| Entidad duplicada (mismo name+kind+namespace) | Backstage actualiza la entidad existente (upsert) | Comportamiento nativo del catálogo |
| Campo obligatorio ausente | Backstage rechaza la entidad con error de validación | Schema validation integrado |

### Estrategia de validación previa

El script `scripts/validate-catalog.sh` ejecuta validación local antes de levantar el ambiente:

```bash
#!/bin/bash
# Valida sintaxis YAML de todas las entidades del catálogo
find catalog/ -name "*.yaml" -exec python3 -c "import yaml,sys; yaml.safe_load(open(sys.argv[1]))" {} \; && echo "✓ Todos los archivos YAML son válidos"
```

---

## Testing Strategy

### Evaluación de aplicabilidad de Property-Based Testing (PBT)

Esta POC es principalmente **infraestructura como código** (Docker Compose, archivos YAML de configuración) y **documentación**. Las operaciones centrales son:

- Levantar contenedores Docker (side-effect, infraestructura)
- Cargar archivos YAML en Backstage (I/O + validación de esquema)
- Visualizar entidades en la UI (rendering)
- Documentar hallazgos (documentación)

Ninguna de estas operaciones involucra lógica de transformación pura con un espacio de entrada amplio que justifique PBT. Por lo tanto, **PBT no aplica** para esta POC.

### Estrategia de pruebas aplicable

#### 1. Smoke Tests — Verificación del ambiente

Verifican que el ambiente Docker Compose levanta correctamente:

```bash
# Test: Backstage responde HTTP 200 en /healthcheck
curl -f http://localhost:7007/healthcheck || exit 1

# Test: PostgreSQL acepta conexiones
docker compose exec postgres pg_isready -U $POSTGRES_USER || exit 1
```

#### 2. Validación de esquema YAML (Schema Validation)

Verifica que todos los `catalog-info.yaml` cumplen el esquema de Backstage:

```bash
# Usando backstage-cli (si está disponible) o validación YAML básica
find catalog/ -name "*.yaml" | xargs -I{} python3 -c "
import yaml, sys
with open('{}') as f:
    doc = yaml.safe_load(f)
    assert 'apiVersion' in doc, 'Falta apiVersion'
    assert 'kind' in doc, 'Falta kind'
    assert 'metadata' in doc, 'Falta metadata'
    assert 'name' in doc['metadata'], 'Falta metadata.name'
    print(f'✓ {} válido')
"
```

#### 3. Integration Tests — Verificación del catálogo cargado

Verifican que las entidades se cargan correctamente en Backstage usando la API REST del catálogo:

```bash
BASE_URL="http://localhost:7007/api/catalog"

# Test: El dominio ficohsa-banking existe
curl -sf "$BASE_URL/entities/by-name/domain/default/ficohsa-banking" | jq '.metadata.name' | grep -q "ficohsa-banking"

# Test: Los 3 sistemas existen (uno por capa)
for system in experience-layer process-layer system-api-layer; do
  curl -sf "$BASE_URL/entities/by-name/system/default/$system" | jq '.metadata.name' | grep -q "$system"
done

# Test: No hay referencias no resueltas
UNRESOLVED=$(curl -sf "$BASE_URL/entities" | jq '[.[] | select(.relations[]?.targetRef | startswith("unknown:"))] | length')
[ "$UNRESOLVED" -eq 0 ] || echo "ERROR: $UNRESOLVED referencias no resueltas"
```

#### 4. Example-Based Unit Tests — Validación de estructura de entidades

Verifican ejemplos concretos de la estructura de entidades:

| Test | Verificación |
|---|---|
| Domain tiene `spec.owner` | `ficohsa-banking.spec.owner` no es nulo |
| Component `mobile-bff` declara `providesApis` | Lista no vacía |
| API `mobile-experience-api` tiene `spec.definition` | Definición OpenAPI presente |
| Resource `postgres-ficohsa-db` tiene `spec.type: database` | Tipo correcto |
| Todas las entidades tienen tag `api-led` | Filtro por tag devuelve todas las entidades de la POC |

#### Resumen de cobertura

| Tipo de test | Herramienta | Cuándo ejecutar |
|---|---|---|
| Smoke tests | `curl` + `bash` | Después de `docker compose up` |
| Schema validation | `python3` + `yaml` | Antes de `docker compose up` (en CI o manualmente) |
| Integration tests | `curl` + `jq` + `bash` | Después de que el catálogo cargue (~30s post-inicio) |
| Example-based | `curl` + `jq` + `bash` | Parte del script de validación post-carga |


---

## Correctness Properties

*Una propiedad es una característica o comportamiento que debe mantenerse verdadero en todas las ejecuciones válidas de un sistema — esencialmente, una declaración formal sobre lo que el sistema debe hacer. Las propiedades sirven como puente entre especificaciones legibles por humanos y garantías de corrección verificables por máquinas.*

**Property-based testing (PBT) no aplica para esta POC.**

El análisis de los criterios de aceptación (prework) clasificó todos los criterios en las categorías SMOKE e INTEGRATION:

- **Requisitos 1.x y 2.x**: Verificaciones de configuración estática (docker-compose.yml, .env.example, .gitignore, README.md). Son comprobaciones de setup de una sola vez — o el archivo tiene la configuración correcta o no. Ejecutar 100 iteraciones no encontraría más bugs que ejecutar 1.
- **Requisitos 3.x y 5.x**: Verificaciones de contenido de documentación (docs/catalog-data-model.md, docs/poc-findings.md). No son funciones con inputs/outputs — son documentos que se revisan manualmente.
- **Requisitos 4.x**: Verificaciones del estado del catálogo Backstage via API REST. Prueban el comportamiento de un servicio externo (Backstage) con un conjunto fijo de entidades, no lógica de transformación propia con un espacio de entrada amplio.

Ningún criterio involucra lógica de transformación pura (parsers, serializadores, algoritmos, reglas de negocio) donde la variación de inputs revelaría bugs adicionales. La estrategia de pruebas apropiada es la combinación de **smoke tests** e **integration tests** descrita en la sección Testing Strategy.

### Property 1: N/A — PBT no aplica

Esta POC es infraestructura como código y documentación. No existen propiedades universales verificables mediante property-based testing. Ver sección Testing Strategy para la estrategia de pruebas aplicable (smoke tests e integration tests).

**Validates: Requirements 1.1, 2.1, 3.1, 4.1, 5.1**

---

## Apéndice: Ejemplos completos de catalog-info.yaml

### Domain: ficohsa-banking

```yaml
# catalog/domains/ficohsa-domain.yaml
apiVersion: backstage.io/v1alpha1
kind: Domain
metadata:
  name: ficohsa-banking
  description: Dominio bancario de Ficohsa — agrupa todos los sistemas del modelo API-Led Connectivity
  tags:
    - api-led
spec:
  owner: group:platform-team
```

### System: experience-layer

```yaml
# catalog/systems/experience-system.yaml
apiVersion: backstage.io/v1alpha1
kind: System
metadata:
  name: experience-layer
  description: Capa Experience API — interfaces orientadas al consumidor final (apps móviles, portales web)
  tags:
    - api-led
    - experience
  annotations:
    api-led-layer: experience
spec:
  owner: group:platform-team
  domain: ficohsa-banking
```

### System: process-layer

```yaml
# catalog/systems/process-system.yaml
apiVersion: backstage.io/v1alpha1
kind: System
metadata:
  name: process-layer
  description: Capa Process API — orquesta lógica de negocio combinando múltiples System APIs
  tags:
    - api-led
    - process
  annotations:
    api-led-layer: process
spec:
  owner: group:platform-team
  domain: ficohsa-banking
```

### System: system-api-layer

```yaml
# catalog/systems/system-api-system.yaml
apiVersion: backstage.io/v1alpha1
kind: System
metadata:
  name: system-api-layer
  description: Capa System API — expone directamente datos y funciones de sistemas backend y legados
  tags:
    - api-led
    - system-layer
  annotations:
    api-led-layer: system
spec:
  owner: group:platform-team
  domain: ficohsa-banking
```

### Component: mobile-bff (Experience)

```yaml
# catalog/components/mobile-bff-component.yaml
apiVersion: backstage.io/v1alpha1
kind: Component
metadata:
  name: mobile-bff
  description: Backend for Frontend para la app móvil de Ficohsa — agrega datos de Process APIs
  tags:
    - api-led
    - experience
  annotations:
    api-led-layer: experience
    backstage.io/techdocs-ref: dir:.
spec:
  type: service
  lifecycle: experimental
  owner: group:mobile-team
  system: experience-layer
  providesApis:
    - mobile-experience-api
  consumesApis:
    - customer-process-api
```

### Component: customer-process-svc (Process)

```yaml
# catalog/components/customer-process-component.yaml
apiVersion: backstage.io/v1alpha1
kind: Component
metadata:
  name: customer-process-svc
  description: Servicio de orquestación de procesos de cliente — combina datos de Core Banking y otros sistemas
  tags:
    - api-led
    - process
  annotations:
    api-led-layer: process
spec:
  type: service
  lifecycle: experimental
  owner: group:backend-team
  system: process-layer
  providesApis:
    - customer-process-api
  consumesApis:
    - core-banking-system-api
```

### Component: core-banking-adapter (System API / Legacy)

```yaml
# catalog/components/core-banking-component.yaml
apiVersion: backstage.io/v1alpha1
kind: Component
metadata:
  name: core-banking-adapter
  description: Adaptador del sistema Core Banking legado — expone sus funciones como System API REST
  tags:
    - api-led
    - system-layer
    - legacy
  annotations:
    api-led-layer: system
    backstage.io/techdocs-ref: dir:.
spec:
  type: service
  lifecycle: production
  owner: group:core-banking-team
  system: system-api-layer
  providesApis:
    - core-banking-system-api
  dependsOn:
    - resource:postgres-ficohsa-db
```

### API: mobile-experience-api

```yaml
# catalog/apis/mobile-experience-api.yaml
apiVersion: backstage.io/v1alpha1
kind: API
metadata:
  name: mobile-experience-api
  description: API Experience para la app móvil — expone productos financieros y cuentas del cliente
  tags:
    - api-led
    - experience
  annotations:
    api-led-layer: experience
spec:
  type: openapi
  lifecycle: experimental
  owner: group:mobile-team
  system: experience-layer
  definition: |
    openapi: "3.0.0"
    info:
      title: Mobile Experience API
      version: "1.0.0"
      description: API de experiencia para la aplicación móvil de Ficohsa
    paths:
      /accounts:
        get:
          summary: Obtiene las cuentas del cliente autenticado
          responses:
            '200':
              description: Lista de cuentas del cliente
      /products:
        get:
          summary: Obtiene los productos financieros disponibles
          responses:
            '200':
              description: Lista de productos financieros
```

### API: customer-process-api

```yaml
# catalog/apis/customer-process-api.yaml
apiVersion: backstage.io/v1alpha1
kind: API
metadata:
  name: customer-process-api
  description: API Process para orquestación de datos de cliente — agrega información de múltiples sistemas
  tags:
    - api-led
    - process
  annotations:
    api-led-layer: process
spec:
  type: openapi
  lifecycle: experimental
  owner: group:backend-team
  system: process-layer
  definition: |
    openapi: "3.0.0"
    info:
      title: Customer Process API
      version: "1.0.0"
      description: API de proceso para orquestación de datos de cliente
    paths:
      /customers/{id}:
        get:
          summary: Obtiene datos completos del cliente incluyendo cuentas y productos
          parameters:
            - name: id
              in: path
              required: true
              schema:
                type: string
          responses:
            '200':
              description: Datos completos del cliente
```

### API: core-banking-system-api

```yaml
# catalog/apis/core-banking-system-api.yaml
apiVersion: backstage.io/v1alpha1
kind: API
metadata:
  name: core-banking-system-api
  description: System API del Core Banking legado — expone operaciones bancarias fundamentales
  tags:
    - api-led
    - system-layer
    - legacy
  annotations:
    api-led-layer: system
spec:
  type: openapi
  lifecycle: production
  owner: group:core-banking-team
  system: system-api-layer
  definition: |
    openapi: "3.0.0"
    info:
      title: Core Banking System API
      version: "1.0.0"
      description: System API del sistema Core Banking de Ficohsa
    paths:
      /accounts/{accountId}:
        get:
          summary: Obtiene información de una cuenta bancaria
          parameters:
            - name: accountId
              in: path
              required: true
              schema:
                type: string
          responses:
            '200':
              description: Información de la cuenta
      /transactions:
        get:
          summary: Obtiene el historial de transacciones
          responses:
            '200':
              description: Lista de transacciones
```

### Resource: postgres-ficohsa-db

```yaml
# catalog/resources/postgres-db-resource.yaml
apiVersion: backstage.io/v1alpha1
kind: Resource
metadata:
  name: postgres-ficohsa-db
  description: Base de datos PostgreSQL del ambiente local de la POC — persistencia del catálogo Backstage
  tags:
    - api-led
    - system-layer
spec:
  type: database
  owner: group:platform-team
  system: system-api-layer
```

---

## Apéndice: docker-compose.yml de referencia

```yaml
# infrastructure/docker-compose.yml
version: '3.8'

services:
  postgres:
    image: postgres:15-alpine
    env_file:
      - .env
    environment:
      POSTGRES_USER: ${POSTGRES_USER}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      POSTGRES_DB: ${POSTGRES_DB}
    volumes:
      - pgdata:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER}"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - backstage-net

  backstage:
    image: backstage/backstage:latest
    env_file:
      - .env
    environment:
      POSTGRES_HOST: postgres
      POSTGRES_PORT: 5432
      POSTGRES_USER: ${POSTGRES_USER}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      POSTGRES_DB: ${POSTGRES_DB}
    ports:
      - "${BACKSTAGE_PORT:-7007}:7007"
    volumes:
      - ../app-config.yaml:/app/app-config.yaml:ro
      - ../catalog:/catalog:ro
    depends_on:
      postgres:
        condition: service_healthy
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:7007/healthcheck"]
      interval: 15s
      timeout: 10s
      retries: 8
      start_period: 30s
    networks:
      - backstage-net

volumes:
  pgdata:

networks:
  backstage-net:
    driver: bridge
```

## Apéndice: .env.example de referencia

```bash
# .env.example
# Variables de entorno para el ambiente local de la POC Backstage

# Puerto del host donde se expondrá Backstage (default: 7007)
# Cambiar si el puerto 7007 ya está en uso en el host
BACKSTAGE_PORT=7007

# Configuración de PostgreSQL
# Host del servicio PostgreSQL (nombre del servicio en Docker Compose)
POSTGRES_HOST=postgres

# Puerto de PostgreSQL (default: 5432)
POSTGRES_PORT=5432

# Usuario de la base de datos PostgreSQL
POSTGRES_USER=backstage

# Contraseña de la base de datos PostgreSQL (cambiar en producción)
POSTGRES_PASSWORD=backstage_secret

# Nombre de la base de datos PostgreSQL
POSTGRES_DB=backstage_catalog
```
