# Modelo de Datos del Catálogo — Backstage Software Catalog

## Introducción

Este documento describe el modelo de datos del catálogo de Backstage y cómo se mapean los activos de software de Ficohsa a las entidades disponibles, siguiendo el modelo **API-Led Connectivity**.

---

## Entidades del Catálogo

Backstage usa un modelo de entidades inspirado en Kubernetes: cada entidad tiene `apiVersion`, `kind`, `metadata` y `spec`.

### Estructura base

```yaml
apiVersion: backstage.io/v1alpha1
kind: <Component|API|System|Domain|Resource>
metadata:
  name: <identificador-kebab-case>   # obligatorio, único por kind+namespace
  namespace: default                  # opcional, "default" si se omite
  description: <texto>               # opcional
  tags:                              # opcional — lista de strings lowercase
    - api-led
    - <experience|process|system-layer>
  annotations:                       # opcional — pares clave-valor
    api-led-layer: <experience|process|system>
spec:
  owner: <group:nombre o user:nombre> # obligatorio en la mayoría de kinds
```

---

## Tipos de Entidad

### Domain

Agrupa Systems relacionados bajo un dominio de negocio.

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único del dominio |
| `metadata.description` | No | Descripción del dominio |
| `metadata.tags` | No | Etiquetas para filtrado |
| `metadata.annotations` | No | Metadatos adicionales |
| `spec.owner` | Sí | Equipo responsable |

**Ejemplo:**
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

---

### System

Agrupa Components y APIs que forman una capacidad de negocio. En el modelo API-Led, cada capa tiene su propio System.

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único del sistema |
| `metadata.description` | No | Descripción del sistema |
| `metadata.tags` | No | Etiquetas para filtrado |
| `metadata.annotations` | No | Incluye `api-led-layer` para identificar la capa |
| `spec.owner` | Sí | Equipo responsable |
| `spec.domain` | No | Domain al que pertenece → genera relación `partOf` |

**Ejemplo:**
```yaml
apiVersion: backstage.io/v1alpha1
kind: System
metadata:
  name: experience-layer
  tags: [api-led, experience]
  annotations:
    api-led-layer: experience
spec:
  owner: group:platform-team
  domain: ficohsa-banking
```

---

### Component

Representa una pieza de software: servicio, librería, sitio web, pipeline de datos, etc.

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único |
| `metadata.description` | No | Descripción del componente |
| `metadata.tags` | No | Etiquetas para filtrado |
| `metadata.annotations` | No | `api-led-layer`, `backstage.io/techdocs-ref` |
| `spec.type` | Sí | `service`, `library`, `website`, `documentation` |
| `spec.lifecycle` | Sí | `experimental`, `production`, `deprecated` |
| `spec.owner` | Sí | Equipo responsable |
| `spec.system` | No | System al que pertenece → genera `partOf` |
| `spec.providesApis` | No | APIs que expone → genera `providesApi` |
| `spec.consumesApis` | No | APIs que consume → genera `consumesApi` |
| `spec.dependsOn` | No | Recursos o componentes de los que depende |

---

### API

Representa una interfaz de programación expuesta por un Component.

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único |
| `metadata.description` | No | Descripción de la API |
| `metadata.tags` | No | Etiquetas para filtrado |
| `metadata.annotations` | No | `api-led-layer` para identificar la capa |
| `spec.type` | Sí | `openapi`, `asyncapi`, `graphql`, `grpc` |
| `spec.lifecycle` | Sí | Estado del ciclo de vida |
| `spec.owner` | Sí | Equipo responsable |
| `spec.system` | No | System al que pertenece |
| `spec.definition` | Sí | Definición inline (YAML/JSON) o referencia a archivo |

---

### Resource

Representa infraestructura o recursos externos consumidos por Components (bases de datos, colas, buckets, etc.).

| Campo | Obligatorio | Descripción |
|---|---|---|
| `metadata.name` | Sí | Identificador único |
| `metadata.description` | No | Descripción del recurso |
| `metadata.tags` | No | Etiquetas para filtrado |
| `spec.type` | Sí | `database`, `s3-bucket`, `message-queue`, `cache`, etc. |
| `spec.owner` | Sí | Equipo responsable |
| `spec.system` | No | System al que pertenece |

---

## Relaciones entre Entidades

| Relación | Dirección | Declarada en | Descripción |
|---|---|---|---|
| `partOf` / `hasPart` | Component → System | `spec.system` del Component | El componente pertenece al sistema |
| `partOf` / `hasPart` | System → Domain | `spec.domain` del System | El sistema pertenece al dominio |
| `providesApi` / `apiProvidedBy` | Component → API | `spec.providesApis` del Component | El componente expone la API |
| `consumesApi` / `apiConsumedBy` | Component → API | `spec.consumesApis` del Component | El componente consume la API |
| `dependsOn` / `dependencyOf` | Component → Resource | `spec.dependsOn` del Component | El componente depende del recurso |
| `ownedBy` / `ownerOf` | Entidad → Group/User | `spec.owner` de la entidad | Propiedad del equipo |

### Diagrama de relaciones

```
Domain: ficohsa-banking
│
├── System: experience-layer
│   ├── Component: mobile-bff  ──providesApi──▶  API: mobile-experience-api
│   └── Component: mobile-bff  ──consumesApi──▶  API: customer-process-api
│
├── System: process-layer
│   ├── Component: customer-process-svc  ──providesApi──▶  API: customer-process-api
│   └── Component: customer-process-svc  ──consumesApi──▶  API: core-banking-system-api
│
└── System: system-api-layer
    ├── Component: core-banking-adapter  ──providesApi──▶  API: core-banking-system-api
    ├── Component: core-banking-adapter  ──dependsOn──▶    Resource: postgres-ficohsa-db
    └── Resource: postgres-ficohsa-db
```

---

## Mapeo API-Led Connectivity → Backstage

| Capa API-Led | System Backstage | Tag | Anotación `api-led-layer` | Tipo de Component |
|---|---|---|---|---|
| Experience API | `experience-layer` | `experience` | `experience` | `service` (BFF, portal web) |
| Process API | `process-layer` | `process` | `process` | `service` (orquestador) |
| System API | `system-api-layer` | `system-layer` | `system` | `service` (adaptador/legacy) |

### Convenciones de etiquetado

- **Todas las entidades** de la POC llevan el tag `api-led`
- Cada entidad lleva además el tag de su capa: `experience`, `process` o `system-layer`
- Los sistemas legados llevan adicionalmente el tag `legacy`
- La anotación `api-led-layer` identifica la capa con los valores: `experience`, `process`, `system`
