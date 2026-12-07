# Estándares de desarrollo aplicados — Gestión de Beneficios ADEX

Este documento describe los estándares, convenciones y buenas prácticas que se aplican hoy en el repositorio. Se elaboró revisando el código y la configuración de la rama `development`. Al final se listan las brechas detectadas, para que no se confundan con estándares ya cumplidos.

Documentos relacionados: [ARQUITECTURA.md](ARQUITECTURA.md) · [MODELO-DATOS.md](MODELO-DATOS.md) · [FASE0-DECISIONES-STUB.md](FASE0-DECISIONES-STUB.md) · [DESPLIEGUE-Y-CARD.md](DESPLIEGUE-Y-CARD.md)

---

## 1. Arquitectura y organización

| Estándar | Aplicación en el proyecto |
|----------|---------------------------|
| Clean Architecture en 4 capas | `Api` → `Application` → `Domain`; `Infrastructure` → `Application`/`Domain`. El dominio no tiene dependencias externas. |
| Monorepo con backend y frontend desacoplados | `src/` (.NET) y `web/` (Angular) se comunican solo por REST JSON. |
| Controllers delgados | Los controllers solo delegan en un App Service. No acceden al `DbContext`. |
| Cadena de llamadas fija | `Controller → AppService → I*Dao → DbContext`. |
| Inversión de dependencias | Las interfaces (`I*Dao`, `IUnitOfWork`, `ICrmEmpresasClient`, `IEmailSender`, `ICurrentUser`) están en `Application/Abstractions`. Las implementaciones están en `Infrastructure`. |
| Patrón Repository/DAO + Unit of Work | Un DAO por agregado. La persistencia se confirma con `IUnitOfWork.SaveChangesAsync()`. |
| Inyección de dependencias | Registro por capa (`AddApplication()`, `AddInfrastructure()`). Los servicios usan ciclo de vida *Scoped*. Los clientes externos usan *Singleton* o `HttpClient` tipado. |
| Constructores primarios (C# 12+) | Dependencias inyectadas con constructor primario, por ejemplo `class X(IDao dao, IUnitOfWork uow)`. |
| Integraciones intercambiables por configuración | CRM (`UseMock`) y correo (`Email:Provider = Logging/Smtp`) se eligen por configuración, sin recompilar. |
| Multi-ambiente | `Development` y `PreProduction` con `appsettings.{Environment}.json`; el proveedor de BD se elige por ambiente. |

---

## 2. Backend (.NET 10 / C#)

### 2.1 Lenguaje y compilación
- `net10.0` en todos los proyectos.
- `<Nullable>enable</Nullable>` y `<ImplicitUsings>enable</ImplicitUsings>` en todos los `.csproj`.
- Tipos anulables explícitos (`string?`, `Task<Canje?>`). Los parámetros de consulta opcionales también son anulables.
- Archivos organizados por responsabilidad: `Entities.cs`, `Dtos.cs`, `Abstractions.cs`, `Daos.cs`, `*Services.cs`.

### 2.2 Convenciones de nombres
- Idioma del dominio: **español** para entidades, campos, mensajes y tablas (`EmpresaAsociada`, `PuntosDisponibles`, `FechaVencimiento`). Los sufijos técnicos van en inglés (`Dao`, `Dto`, `Request`, `AppService`).
- PascalCase para tipos y miembros. Los campos privados y parámetros usan camelCase.
- Métodos asíncronos con sufijo `Async`.
- Fechas en UTC con sufijo `Utc` (`FechaProcesoUtc`, `FechaSolicitudUtc`). Las fechas de calendario sin hora usan `DateOnly`.

### 2.3 DTOs y contratos
- DTOs y requests como **`record`** inmutables (`CreateCanjeRequest`, `CanjeDto`).
- Nunca se exponen entidades de dominio por la API. El mapeo entidad ↔ DTO ocurre en la capa Application, con métodos `Map` privados.
- Paginación uniforme con `PagedResult<T>` y parámetros `page`/`pageSize`.

### 2.4 API REST
- Versionado en ruta: `api/v1/...`.
- `[ApiController]` con rutas por convención (`[controller]`) y restricciones de ruta (`{id:int}`).
- Se propaga `CancellationToken` en todos los endpoints y servicios.
- `GET {id}` devuelve `404 NotFound` cuando no existe.
- OpenAPI habilitado en desarrollo (`/openapi/v1.json`).
- Colección Postman versionada en `postman/`.

### 2.5 Seguridad
- Autenticación **JWT Bearer** con validación de emisor, audiencia, vigencia y firma.
- **La clave JWT es obligatoria fuera de `Development`:** si falta `Authentication__DevJwt__Key`, la API no arranca. La clave de respaldo solo existe en desarrollo.
- `[Authorize]` a nivel de controller. Se refina por acción con `[Authorize(Roles = "...")]`.
- Roles: `Administrador`, `Operador`, `Consulta`, `GestionBeneficios`. Las operaciones de escritura y sincronización se limitan a Administrador/Operador.
- CORS con política nombrada (`spa`) y orígenes tomados de configuración. En PreProduction la SPA y la API comparten origen.
- Secretos solo por variables de entorno del servidor (`ConnectionStrings__Beneficios`, `Authentication__DevJwt__Key`, `Email__User`, `Email__Password`). `appsettings.PreProduction.json` solo trae placeholders. `.gitignore` excluye `appsettings.*.local.json` y `*.db`.
- Acceso a datos solo con EF Core/LINQ (consultas parametrizadas). No hay SQL concatenado.

### 2.6 Manejo de errores
- `ExceptionMiddleware` único y global, primero en el pipeline. Registra con `ILogger` y responde JSON camelCase `{ code, message }`.
- Mapeo de excepciones a HTTP:

| Excepción | HTTP |
|-----------|------|
| `KeyNotFoundException` | 404 |
| `UnauthorizedAccessException` | 403 |
| `InvalidOperationException` / `ArgumentException` | 400 |
| Otras | 500 |

- Las reglas de negocio lanzan excepciones con mensajes claros en español.
- El arranque tolera la caída del CRM: si la sincronización inicial falla, queda un warning y la API arranca igual.

### 2.7 Reglas de negocio
- Reglas puras en el dominio, sin dependencias de EF ni HTTP (`PuntosCalculator`, constante `DiasPorMes = 30`).
- Redondeo monetario explícito: `Math.Round(..., 2, MidpointRounding.AwayFromZero)`.
- Consumo de puntos **FIFO por vencimiento** (lotes ordenados por `FechaVencimiento`, luego `LoteId`).
- Decisiones provisionales documentadas en código y en `FASE0-DECISIONES-STUB.md`.

### 2.8 Idempotencia
- `IdempotencyKey` obligatorio en el canje. Una repetición devuelve el resultado original.
- Índice único en base de datos sobre `Canje.IdempotencyKey` y `PuntoMovimiento.IdempotencyKey`.
- Claves determinísticas para movimientos generados por el sistema: `ACUM-{contratacionId}`, `CANJE-{id}-LOTE-{id}`, `VENC-{lote}-{yyyyMMdd}`.
- La carga masiva de alumnos es idempotente: repetir el mismo archivo no duplica alumnos, informa los existentes.

### 2.9 Auditoría y trazabilidad
- `AuditoriaEvento` registra usuario, acción, entidad, id y valor nuevo (JSON) en las operaciones de escritura, incluidas las cargas masivas (`CARGA_VALIDAR`, `CARGA_ALUMNOS`).
- El usuario actual se obtiene de la abstracción `ICurrentUser`. Los servicios no leen `HttpContext`.
- El ledger de puntos es de solo agregar: lotes y movimientos tipados (acumulación, canje, vencimiento).

### 2.10 Persistencia (EF Core)
- Mapeo con Fluent API en `BeneficiosDbContext`. No se usan data annotations en las entidades.
- Nombres de tabla en singular y explícitos (`ToTable("EmpresaAsociada")`).
- `HasMaxLength` en todos los textos acotados. Precisión monetaria `HasPrecision(18, 2)`.
- Índices únicos para claves de negocio (RUC, CRM id, código de alumno, código de plantilla, clave de configuración).
- Índices compuestos para las consultas frecuentes (`EmpresaId + FechaVencimiento`, `Entidad + FechaUtc`).
- **Esquema por proveedor:** SQL Server usa migraciones EF Core versionadas (`MigrateAsync`) y un script idempotente revisable por el DBA (`database/preprod-schema.sql`). SQLite (desarrollo) usa `EnsureCreatedAsync`.
- Los *schema patchers* (`EmpresaSchemaPatcher`, `AlumnoSchemaPatcher`) quedan como red de seguridad idempotente para bases preexistentes.
- Consultas de dashboard con `GROUP BY` en base de datos, sin cargar miles de filas en memoria.
- Trabajos en segundo plano con `BackgroundService` e intervalo configurable (`Jobs:IntervalMinutes`).

### 2.11 Integraciones externas
- Patrón *Options* con `SectionName` (`CrmEmpresasOptions`, `CrmAlumnosOptions`, `EmailOptions`) y valores por defecto razonables, incluido el timeout.
- Cliente HTTP, `Mapper` y modelos de API separados por responsabilidad (`*HttpClient`, `*Mapper`, `*ApiModels`).
- Proveedor de token aislado (`CrmEmpresasTokenProvider`).
- Correo: `SmtpEmailSender` o `LoggingEmailSender` según configuración; `Email__OverrideTo` redirige todos los envíos a un buzón de prueba. Plantillas con tags renderizadas de forma central (`PlantillaRender`).
- Cargas masivas con dos modalidades: migración de contrataciones (validar, previsualizar y confirmar) y alta de alumnos en un paso con reporte de existentes.

---

## 3. Frontend (Angular 22)

### 3.1 Estructura
- `core/` (transversal), `features/` (una carpeta por pantalla) y `shared/` (UI reutilizable).
- Componentes **standalone**, con carga diferida por ruta (`loadComponent`).
- Un único gateway HTTP (`ApiService`) y modelos TypeScript en `core/models.ts`.
- Pantallas complejas divididas en secciones: Carga masiva usa pestañas con un componente por sección (`cargas-migracion`, `cargas-alumnos`).

### 3.2 Estado y reactividad
- **Signals** para el estado local (`signal`, `computed`). RxJS solo para HTTP y flujos asíncronos como autocompletar con `Subject`.
- Sin store global (NgRx). Es una decisión consciente, dado el tamaño del sistema.
- Inyección con `inject()` y campos `private readonly`.
- Plantillas con control de flujo moderno (`@if`, `@for ... track`).
- Aplicación *zoneless*.

### 3.3 Seguridad y control de acceso
- `authGuard` para el shell. `roleGuard` por ruta, que lee `data.roles`.
- `authInterceptor` funcional: añade el Bearer y hace logout ante 401, excepto en el login.
- Visibilidad de acciones por rol (`canWrite`, directiva `role-if`). La API sigue siendo la autoridad real.

### 3.4 UX y consistencia
- Angular Material 3 con tokens ADEX (`_tokens.scss`, `_theme.scss`).
- Componentes compartidos para estados: `loading-state`, `empty-state`, `page-header`, `kpi-card`, `status-chip`.
- Notificaciones centralizadas (`NotifyService`) y traducción de errores HTTP (`http-error.ts`).
- Formularios reactivos tipados (`FormBuilder`) con mensajes de validación (`mat-error`).
- Paginación en tablas.

### 3.5 Calidad y formato
- TypeScript con `noImplicitOverride`, `noImplicitReturns`, `noFallthroughCasesInSwitch` y `noPropertyAccessFromIndexSignature`.
- Compilador Angular con `strictInjectionParameters` y `strictInputAccessModifiers`.
- Prettier: `printWidth` 100 y comillas simples.
- `.editorconfig`: UTF-8, 2 espacios, LF final de archivo y sin espacios sobrantes.
- Entornos separados: `environment.ts` (desarrollo) y `environment.preproduction.ts`. En desarrollo se usa `proxy.conf.json`.

---

## 4. Pruebas

| Proyecto | Alcance |
|----------|---------|
| `tests/GestionBeneficios.Domain.Tests` | `PuntosCalculator`: ejemplo 1300×3=3900, fecha inválida, periodo preliminar sin puntos, mes de 30 días. |
| `tests/GestionBeneficios.Application.Tests` | Reglas de puntos con `[Theory]`/`[InlineData]`. |
| `tests/GestionBeneficios.Infrastructure.Tests` | Integridad referencial con SQLite en memoria: existen las FK, ninguna borra en cascada (salvo el detalle de carga), se rechazan huérfanos y no se puede borrar una empresa con historial. |

- Framework: xUnit. Patrón de nombres `Escenario_Resultado`, en español.
- Prioridad: pruebas unitarias sobre reglas de negocio puras.
- Ejecución: `dotnet test`.
- Verificación manual de cada cambio: compilación del backend y del frontend, y prueba de los endpoints afectados con datos reales.

---

## 5. Control de versiones, entrega y despliegue

- Solución `.slnx` con proyectos `src/*` y `tests/*`.
- Ramas: `main` y `development`. El código para preproducción sale de `development`.
- `.gitignore` para `bin/`, `obj/`, `node_modules/`, bases `*.db`, archivos locales de configuración y `tmp/`.
- Dependencias NuGet con versión fija (por ejemplo `10.0.11`), no rangos.
- Documentación en `docs/` (Markdown con diagramas Mermaid y versión Word), más `README.md` y colección Postman.
- Despliegue con scripts versionados en `deploy/` (`Package-Deploy`, `Check-Prerequisites`, `Deploy-PreProduction`, `Update-PreProduction`). La actualización respalda la versión actual antes de reemplazarla, admite `-WhatIf` y verifica `/api/health`.
- Los secretos no se versionan ni se escriben a archivos desde los scripts.

---

## 6. Brechas detectadas (no son estándares cumplidos)

Se dejan aquí para que el equipo decida si se incorporan.

| # | Observación | Impacto | Sugerencia |
|---|-------------|---------|------------|
| 0 | ~~Relaciones sin clave foránea en la base (`PuntoLote`, `PuntoMovimiento`, `CorreoEnviado`) y columna sombra `EmpresaAsociadaEmpresaId`.~~ | **Resuelta** con la migración `AgregarClavesForaneas`: 13 FK reales, todas `NO ACTION` salvo `CargaMasivaDetalle`. Cubierta por `tests/GestionBeneficios.Infrastructure.Tests`. | — |
| 1 | `CanjeAppService.CrearAsync` documenta "atómico (transacción)", pero no se encontró `BeginTransaction` explícito ni token de concurrencia. Hay varios `SaveChanges` en el flujo. | Riesgo de saldo inconsistente o doble consumo con canjes simultáneos. | Transacción explícita y un único `SaveChanges` por operación, o `RowVersion` en `PuntoLote`. |
| 2 | El login sigue siendo el JWT de desarrollo (`POST /auth/dev-token`): acepta cualquier usuario y rol sin contraseña, también en PreProduction. | Seguridad: cualquiera con acceso a la URL puede entrar como Administrador. | Restringir por red o reemplazar por Login Centros Académico antes de exponerlo. |
| 3 | El `ExceptionMiddleware` devuelve `ex.Message` también en 500. | Puede filtrar detalles internos. | Mensaje genérico en 500 y detalle solo en log. Usar `ProblemDetails`. |
| 4 | No hay validación declarativa de requests (DataAnnotations/FluentValidation). Las validaciones están dentro de los servicios. | Reglas dispersas y poco uniformes. | Validadores por request. |
| 5 | Todos los controllers están en un solo archivo (`ApiControllers.cs`), y los App Services en pocos archivos grandes. | Mantenibilidad. | Un archivo por controller y por servicio. |
| 6 | Los App Services son clases concretas, sin interfaz. | Menor facilidad para simular en pruebas. | Interfaces si se amplían las pruebas. |
| 7 | Cobertura de pruebas limitada al cálculo de puntos y a la integridad referencial del modelo. No hay pruebas de canje, vencimiento, cargas masivas ni de frontend. | Riesgo de regresiones. | Pruebas de integración con SQLite en memoria para canje, vencimiento y cargas. |
| 8 | No hay `.editorconfig` ni analizadores .NET a nivel de solución, ni `TreatWarningsAsErrors`. | Estilo C# no forzado. | Agregar `.editorconfig` raíz y `Directory.Build.props`. |
| 9 | No se encontró pipeline CI/CD. El empaquetado y el despliegue son manuales con scripts. | Build y pruebas no automatizados. | Pipeline con `dotnet build/test` y `ng build/test`. |
| 10 | `npm audit --omit=dev` reporta 2 avisos altos: `@angular/router` 22.0.0–22.2.0 (denegación de servicio solo en renderizado en servidor, que la aplicación **no usa**) y `zod` < 4.6.6 (consumo de memoria al validar colecciones enormes). El `npm audit` completo incluye más avisos, de herramientas de desarrollo. | Bajo en la práctica (SPA sin SSR), pero conviene actualizar. | Subir `@angular/router` y `zod` con `npm audit fix` en una rama aparte y probar la interfaz completa antes de desplegar. |
| 11 | Con un proxy corporativo, `ng build` de producción puede fallar al descargar fuentes de Google (certificado). | Bloquea el empaquetado en esa máquina. | `deploy\Preparar-Actualizacion.ps1` ya define `NODE_OPTIONS=--use-system-ca`. Para builds manuales, definir esa variable. |

**Resueltas en `development`:** migraciones EF para SQL Server, clave JWT obligatoria fuera de desarrollo, envío SMTP real, multi-ambiente y scripts de despliegue.

**Parcialmente resuelta en `feature/carga-masiva-alumnos`:** vulnerabilidad de `System.Security.Cryptography.Pkcs` (GHSA-846f-f764-76mx, alta, y GHSA-2fmv-rv2c-59x7, moderada), que el grafo de NuGet resolvía en 9.0.11 por `Microsoft.Data.SqlClient`.

- Se fijó `9.0.21` en `GestionBeneficios.Infrastructure.csproj`. Eso corrige el grafo de compilación y la auditoría de NuGet (`dotnet list package --vulnerable` sale limpio).
- **En ejecución la app no usa ese paquete:** el framework compartido `Microsoft.AspNetCore.App` trae su propio `System.Security.Cryptography.Pkcs.dll`, así que el paquete se excluye de `publish` y se carga la copia del runtime instalado.
- **La corrección efectiva en el servidor** es mantener actualizado el **ASP.NET Core Hosting Bundle** con una versión de servicio publicada después del aviso (13 de octubre de 2026). Ver el checklist de `DESPLIEGUE-Y-CARD.md`.
- Quitar el pin cuando el SqlClient resuelto ya traiga `Pkcs >= 9.0.21`.

---

*Elaborado a partir de la revisión del código fuente y la configuración de la rama `development`. Los puntos de la sección 6 se verificaron por búsqueda en el código.*
