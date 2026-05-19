# Requirements Document

## Introduction

Esta POC (Prueba de Concepto) tiene como objetivo evaluar la plataforma **Backstage** de Spotify como solución para implementar un catálogo de software institucional en Ficohsa. El catálogo documentará y organizará los activos de software de la organización: Servicios, APIs y Sistemas Legados, siguiendo el modelo de colaboración **API-Led Connectivity** (Experience APIs, Process APIs, System APIs).

El alcance de la POC incluye:

- Un ambiente local reproducible mediante Docker Compose (Backstage + PostgreSQL)
- Una estructura de carpetas y recursos para la POC
- Un modelo de datos documentado para las entidades del catálogo
- Entidades de ejemplo configuradas bajo el modelo API-Led Connectivity
- Documentación del proceso y hallazgos

---

## Glossary

- **Backstage**: Plataforma open-source de Spotify para construir portales de desarrollo interno (IDP). Provee un Software Catalog, TechDocs, y un sistema de plugins.
- **Software_Catalog**: Módulo de Backstage que centraliza el registro y la visualización de todos los activos de software de una organización.
- **API-Led_Connectivity**: Modelo de arquitectura que organiza las APIs en tres capas: Experience, Process y System.
- **Experience_API**: API de la capa superior que expone funcionalidades orientadas al consumidor final (apps móviles, portales web).
- **Process_API**: API de la capa intermedia que orquesta y combina datos de múltiples System APIs para implementar lógica de negocio.
- **System_API**: API de la capa inferior que expone directamente los datos y funciones de un sistema o recurso backend.
- **Component**: Entidad de Backstage que representa una pieza de software (servicio, librería, sitio web, etc.).
- **API**: Entidad de Backstage que representa una interfaz de programación expuesta por un Component.
- **System**: Entidad de Backstage que agrupa Components y APIs relacionados que forman una capacidad de negocio.
- **Domain**: Entidad de Backstage que agrupa Systems relacionados bajo un dominio de negocio.
- **Resource**: Entidad de Backstage que representa infraestructura o recursos externos consumidos por Components (bases de datos, colas, buckets, etc.).
- **Docker_Compose**: Herramienta para definir y ejecutar aplicaciones multi-contenedor con Docker.
- **PostgreSQL**: Sistema de gestión de bases de datos relacional usado como backend de persistencia de Backstage.
- **Catalog_Info_File**: Archivo YAML (`catalog-info.yaml`) que define una entidad del catálogo de Backstage.
- **TechDocs**: Plugin de Backstage que genera documentación técnica a partir de archivos Markdown.
- **POC**: Prueba de Concepto. Ejercicio acotado para validar la viabilidad de una tecnología o enfoque.
- **Legacy_System**: Sistema de software existente con integración limitada, generalmente expuesto a través de System APIs.

---

## Requirements

### Requirement 1: Ambiente Local con Docker Compose

**User Story:** Como ingeniero de plataforma, quiero levantar un ambiente local de Backstage con todas sus dependencias usando Docker Compose, para poder evaluar la plataforma sin necesidad de infraestructura en la nube.

#### Acceptance Criteria

1. THE Docker_Compose SHALL incluir un servicio de Backstage y un servicio de PostgreSQL como dependencias mínimas del ambiente local.
2. WHEN el comando `docker compose up` es ejecutado, THE Docker_Compose SHALL iniciar todos los servicios y dejar Backstage accesible en `http://localhost:7007` respondiendo con HTTP 200 en menos de 120 segundos.
3. THE Docker_Compose SHALL definir variables de entorno para la configuración de la conexión a PostgreSQL (host, puerto, usuario, contraseña, base de datos) sin incluir credenciales en texto plano en el archivo `docker-compose.yml`; todos los valores sensibles SHALL ser leídos desde un archivo `.env` referenciado mediante la directiva `env_file`.
4. WHEN el servicio de PostgreSQL no está disponible al iniciar, THE Backstage_Service SHALL alcanzar un estado saludable (HTTP 200 en `/healthcheck`) dentro de los 60 segundos posteriores a que PostgreSQL esté disponible, sin intervención manual.
5. THE Docker_Compose SHALL definir volúmenes persistentes para los datos de PostgreSQL, de modo que los datos del catálogo sobrevivan reinicios del contenedor.
6. WHEN el archivo `app-config.yaml` existe en la raíz del proyecto, THE Docker_Compose SHALL montarlo como volumen de solo lectura en la ruta `/app/app-config.yaml` dentro del contenedor de Backstage.
7. IF el puerto 7007 ya está en uso en el host, THEN THE README SHALL documentar cómo cambiar el mapeo de puertos mediante la variable de entorno `BACKSTAGE_PORT` en el archivo `.env`.

---

### Requirement 2: Estructura de Carpetas del Proyecto POC

**User Story:** Como miembro del equipo, quiero una estructura de carpetas clara y documentada para la POC, para que todos los recursos, configuraciones y documentación estén organizados de forma predecible.

#### Acceptance Criteria

1. THE POC SHALL organizar sus recursos en las siguientes carpetas raíz: `infrastructure/` (configuración de Docker Compose y archivos de entorno), `catalog/` (entidades del catálogo en YAML), `docs/` (documentación técnica en Markdown) y `scripts/` (scripts de utilidad).
2. THE POC SHALL incluir un archivo `README.md` en la raíz del proyecto que contenga como mínimo las siguientes secciones: descripción del proyecto, estructura de carpetas, prerrequisitos con versiones específicas (Docker, Docker Compose, Node.js si aplica), y pasos numerados para levantar el ambiente.
3. IF un nuevo colaborador clona el repositorio y sigue los pasos del `README.md`, THEN THE POC SHALL permitirle tener la interfaz de Backstage accesible en el puerto documentado en menos de 30 minutos, contados desde el momento del clonado.
4. THE POC SHALL incluir un archivo `.env.example` con todas las variables de entorno requeridas, donde cada variable incluya un comentario inline que describa su propósito y el formato esperado de su valor.
5. THE POC SHALL incluir un archivo `.gitignore` que excluya explícitamente los siguientes patrones: `.env`, `node_modules/`, `dist/`, `build/`, `*.tgz`, `data/`, `volumes/`.

---

### Requirement 3: Modelo de Datos del Catálogo

**User Story:** Como arquitecto de software, quiero un documento que describa el modelo de datos del catálogo de Backstage, para entender cómo mapear los activos de software de Ficohsa a las entidades disponibles.

#### Acceptance Criteria

1. THE POC SHALL incluir un documento `docs/catalog-data-model.md` que describa cada tipo de entidad del catálogo: Component, API, System, Domain y Resource.
2. THE POC SHALL documentar para cada entidad: su propósito, sus campos obligatorios (`apiVersion`, `kind`, `metadata.name`, `spec`), sus campos opcionales mínimos (`metadata.description`, `metadata.tags`, `metadata.annotations`, `spec.owner`) y sus relaciones con otras entidades.
3. THE POC SHALL incluir un diagrama o tabla que muestre las relaciones entre entidades, cubriendo como mínimo: Component `providesApi` API, Component `consumesApi` API, Component `partOf` System, System `partOf` Domain, Component `dependsOn` Resource.
4. THE POC SHALL documentar el mapeo entre las tres capas de API-Led Connectivity y los tipos de entidades de Backstage, especificando para cada capa (Experience, Process, System API) el valor de tag a usar (`experience`, `process`, `system-layer`) y el nombre de la anotación identificadora (`api-led-layer`).
5. WHEN un tipo de entidad no incluido en la lista inicial (Component, API, System, Domain, Resource) es identificado durante la POC, THE POC SHALL actualizar `docs/catalog-data-model.md` para incluir dicha entidad con su propósito, campos obligatorios, campos opcionales mínimos y relaciones.

---

### Requirement 4: Entidades de Ejemplo — Modelo API-Led Connectivity

**User Story:** Como arquitecto de APIs, quiero entidades de ejemplo configuradas en el catálogo que representen las tres capas del modelo API-Led Connectivity, para validar que Backstage puede representar fielmente nuestra arquitectura.

#### Acceptance Criteria

1. THE Software_Catalog SHALL incluir al menos un Domain que agrupe todos los Systems de la POC mediante la relación `partOf`.
2. THE Software_Catalog SHALL incluir al menos un System por cada capa del modelo API-Led_Connectivity (Experience, Process, System API), cada uno con la anotación `api-led-layer` establecida al valor correspondiente.
3. THE Software_Catalog SHALL incluir al menos un Component de tipo `service` por cada capa del modelo API-Led_Connectivity, donde cada Component declare la relación `providesApi` apuntando a su API asociada.
4. WHEN una entidad Component es registrada con relaciones `providesApi` y `consumesApi`, THE Software_Catalog SHALL mostrar en la vista de grafo de dependencias todos los nodos y aristas correspondientes a dichas relaciones sin nodos huérfanos.
5. THE Software_Catalog SHALL incluir al menos un Component de tipo `service` que represente un Legacy_System, con la anotación `backstage.io/techdocs-ref` y el tag `legacy`, expuesto mediante una System_API.
6. THE Software_Catalog SHALL incluir al menos un Resource de tipo `database` asociado a un Component mediante la relación `dependsOn`, representando la base de datos PostgreSQL del ambiente local.
7. WHEN todas las entidades de ejemplo son cargadas, THE Software_Catalog SHALL mostrar el grafo completo de dependencias entre las tres capas con cero referencias no resueltas (unresolved references) reportadas por el validador del catálogo.
8. THE Software_Catalog SHALL asignar los tags de la siguiente manera: el tag `api-led` en todas las entidades de la POC, y el tag `experience`, `process` o `system-layer` en cada entidad según la capa a la que pertenece.

---

### Requirement 5: Documentación del Proceso y Hallazgos de la POC

**User Story:** Como líder técnico, quiero un documento de hallazgos de la POC, para tomar una decisión informada sobre la adopción de Backstage como plataforma de catálogo de software en Ficohsa.

#### Acceptance Criteria

1. THE POC SHALL incluir un documento `docs/poc-findings.md` con las siguientes secciones: Resumen Ejecutivo, Proceso de Instalación y Configuración, Evaluación de Capacidades, Limitaciones Identificadas, Recomendaciones y Pasos hacia Producción.
2. THE POC SHALL documentar el proceso de instalación y configuración de Backstage, incluyendo cada problema encontrado con su descripción, causa raíz y solución aplicada.
3. THE POC SHALL evaluar y documentar al menos los siguientes aspectos de Backstage: facilidad de configuración, capacidad de representar el modelo API-Led Connectivity, experiencia de usuario del catálogo, y opciones de integración con sistemas existentes; cada aspecto SHALL incluir una conclusión explícita sobre su viabilidad para Ficohsa.
4. THE POC SHALL incluir una sección de recomendaciones con una conclusión binaria (adoptar / no adoptar) sobre si Backstage es adecuado para las necesidades de Ficohsa, con justificación trazable a los hallazgos documentados en la sección de evaluación.
5. WHEN se identifique una limitación técnica de Backstage durante la POC, THE POC SHALL documentarla en la sección de limitaciones con su workaround conocido o una declaración explícita de que no existe workaround disponible.
6. THE POC SHALL documentar los pasos necesarios para migrar de la configuración local de la POC a un ambiente de producción, cubriendo como mínimo: autenticación de usuarios, gestión de secretos, dimensionamiento de infraestructura y estrategia de backup/recovery.
