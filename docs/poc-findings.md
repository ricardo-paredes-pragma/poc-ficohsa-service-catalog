# Hallazgos de la POC — Backstage Software Catalog

> **Estado:** En progreso — este documento se completa durante y después de la ejecución de la POC.

---

## Resumen Ejecutivo

_Completar al finalizar la POC._

---

## Proceso de Instalación y Configuración

### Ambiente Docker Compose

| Paso | Descripción | Resultado | Problemas encontrados |
|---|---|---|---|
| Levantar PostgreSQL | `docker compose up postgres` | — | — |
| Levantar Backstage | `docker compose up backstage` | — | — |
| Cargar entidades del catálogo | Backstage lee los archivos YAML al iniciar | — | — |

### Problemas y Soluciones

_Documentar aquí cada problema encontrado durante la instalación con su causa raíz y solución._

| Problema | Causa raíz | Solución aplicada |
|---|---|---|
| — | — | — |

---

## Evaluación de Capacidades

### 1. Facilidad de Configuración

**Descripción:** Evalúa qué tan fácil es instalar, configurar y mantener Backstage.

| Aspecto | Observación | Calificación (1-5) |
|---|---|---|
| Instalación inicial | — | — |
| Configuración de `app-config.yaml` | — | — |
| Gestión de plugins | — | — |
| Curva de aprendizaje | — | — |

**Conclusión de viabilidad:** _Completar._

---

### 2. Representación del Modelo API-Led Connectivity

**Descripción:** Evalúa si Backstage puede representar fielmente las tres capas del modelo API-Led.

| Aspecto | Observación | Resultado |
|---|---|---|
| Modelado de Domain/System/Component/API | — | — |
| Grafo de dependencias entre capas | — | — |
| Filtrado por tags y anotaciones | — | — |
| Visualización de relaciones `providesApi`/`consumesApi` | — | — |

**Conclusión de viabilidad:** _Completar._

---

### 3. Experiencia de Usuario del Catálogo

**Descripción:** Evalúa la usabilidad de la interfaz de Backstage para los equipos de desarrollo.

| Aspecto | Observación | Calificación (1-5) |
|---|---|---|
| Navegación por entidades | — | — |
| Búsqueda y filtrado | — | — |
| Vista de grafo de dependencias | — | — |
| Documentación TechDocs integrada | — | — |

**Conclusión de viabilidad:** _Completar._

---

### 4. Opciones de Integración con Sistemas Existentes

**Descripción:** Evalúa las capacidades de integración de Backstage con el ecosistema de Ficohsa.

| Sistema / Herramienta | Tipo de integración | Disponibilidad | Observación |
|---|---|---|---|
| GitHub / GitLab | SCM integration | Plugin oficial | — |
| Jenkins / GitHub Actions | CI/CD | Plugin oficial | — |
| Jira | Issue tracking | Plugin oficial | — |
| Sistemas legados | Custom plugin / REST | Requiere desarrollo | — |

**Conclusión de viabilidad:** _Completar._

---

## Limitaciones Identificadas

_Documentar cada limitación técnica encontrada durante la POC._

| # | Limitación | Impacto | Workaround |
|---|---|---|---|
| 1 | — | — | — |

---

## Recomendaciones

### Conclusión

> **Decisión:** [ ] Adoptar Backstage &nbsp;&nbsp; [ ] No adoptar Backstage
>
> _Completar con justificación trazable a los hallazgos de la sección de evaluación._

### Justificación

_Completar al finalizar la POC._

---

## Pasos hacia Producción

_Completar al finalizar la evaluación._

| Área | Consideración | Acción requerida |
|---|---|---|
| **Autenticación de usuarios** | Backstage soporta OAuth2/OIDC (GitHub, Google, Okta, etc.) | Configurar proveedor de identidad corporativo |
| **Gestión de secretos** | Las credenciales no deben estar en `app-config.yaml` | Usar variables de entorno inyectadas por el orquestador (K8s Secrets, Vault) |
| **Dimensionamiento de infraestructura** | La imagen oficial es un punto de partida; producción requiere recursos dedicados | Definir CPU/memoria según carga esperada; considerar Kubernetes |
| **Backup y recovery** | Los datos del catálogo se persisten en PostgreSQL | Implementar backups periódicos de la base de datos; documentar RTO/RPO |
| **Alta disponibilidad** | La configuración de la POC es single-node | Evaluar despliegue multi-réplica con load balancer |
| **Actualización de Backstage** | Backstage tiene releases frecuentes | Definir proceso de actualización y pruebas de regresión |
