# Scripts de base de datos — PreProducción (SQL Server 2022)

Esta carpeta contiene los artefactos de esquema para desplegar la base de datos en el
ambiente de **PreProducción**.

## `preprod-schema.sql`

Script **idempotente** generado por EF Core a partir de las migraciones `InitialCreate` y `AgregarClavesForaneas`.

- Se puede ejecutar **múltiples veces sin error**: cada objeto se crea solo si no existe
  (verifica la tabla `__EFMigrationsHistory` antes de aplicar la migración).
- Crea las 14 tablas del sistema con sus índices únicos y compuestos, y las 13 claves foráneas.
- Usa tipos nativos de SQL Server: `nvarchar`, `datetime2`, `decimal(18,2)`, `bit`, `bigint`, `date`, `IDENTITY`.

### Cómo aplicarlo (opción recomendada para el DBA)

1. Conectarse con SSMS al servidor `10.31.1.220`.
2. Seleccionar la base de datos `BD_SISTEMA_GESTION_BENEFICIOS_EMPRESAS`.
3. Abrir y **revisar** `preprod-schema.sql`.
4. Ejecutar el script. Al terminar, la BD tendrá el esquema completo y la migración
   quedará registrada en `__EFMigrationsHistory`.

La cuenta SQL usada necesita permiso para **crear tablas** en la base de datos.

### Alternativa: aplicar migración desde la CLI

Solo si se prefiere aplicar directamente con la herramienta (requiere conectividad y
la cadena de conexión como variable de entorno, nunca en el repo):

```powershell
$env:ASPNETCORE_ENVIRONMENT = "PreProduction"
$env:ConnectionStrings__Beneficios = "Server=10.31.1.220;Database=BD_SISTEMA_GESTION_BENEFICIOS_EMPRESAS;User Id=<usuario>;Password=<clave>;TrustServerCertificate=True;Encrypt=True"
dotnet ef database update --project src\GestionBeneficios.Infrastructure --startup-project src\GestionBeneficios.Api
```

## `verificar-huerfanos.sql` — ejecutar ANTES de desplegar `AgregarClavesForaneas`

La migración `20261207150107_AgregarClavesForaneas` crea 6 claves foráneas nuevas y quita el borrado en
cascada de las existentes. Si la base tiene registros que apuntan a padres inexistentes ("huérfanos"),
no se puede crear la FK y **la API no arranca** (aplica la migración al iniciar).

1. Conectarse con SSMS a `BD_SISTEMA_GESTION_BENEFICIOS_EMPRESAS`.
2. Ejecutar `verificar-huerfanos.sql`. Es **solo lectura**.
3. Debe devolver `TotalHuerfanos = 0` en las 6 filas.
   - **Todo en 0:** se puede desplegar.
   - **Alguna fila > 0:** **no desplegar**. Ejecutar la consulta de detalle de esa relación (al final del
     script, comentada) y enviar el resultado a desarrollo para decidir cómo corregir esos registros.

Si la migración falla igual al arrancar, EF la revierte completa (se ejecuta en una transacción) y basta con
restaurar el respaldo de binarios que crea `Update-PreProduction.ps1`.

## `GestionBeneficios-script-completo.sql` — entregable para el cliente

Script T-SQL de creación completa de la base (tablas, PK, FK, índices y datos iniciales), sin la tabla
interna `__EFMigrationsHistory`. Pensado para una **base vacía**. Ver su cabecera.

## Regenerar el script

`dotnet-ef` está fijado como herramienta local (`dotnet-tools.json`): ejecutar `dotnet tool restore` una vez.
Los comandos deben correr con el **proveedor SQL Server**; con el valor por defecto (SQLite) EF genera
tipos SQLite y la migración queda inservible:

```powershell
$env:Database__Provider = "SqlServer"
$env:ConnectionStrings__Beneficios = "Server=(localdb)\nodb;Database=Diseno;Trusted_Connection=True"  # no se conecta
```

Si el modelo cambia y se añade una nueva migración, regenerar el script idempotente:

```powershell
dotnet ef migrations script --idempotent `
  --project src\GestionBeneficios.Infrastructure `
  --startup-project src\GestionBeneficios.Api `
  --output database\preprod-schema.sql
```

## Estrategia de esquema por proveedor

La aplicación decide cómo crear el esquema según el proveedor activo (en `SeedAsync`):

| Ambiente | Proveedor | Mecanismo | Migraciones |
|----------|-----------|-----------|-------------|
| Development | SQLite (`gestion-beneficios.db`) | `EnsureCreatedAsync()` | No las usa |
| PreProduction | SQL Server 2022 | `MigrateAsync()` (o el script `preprod-schema.sql`) | Sí |

**Por qué así:** una migración EF Core se genera para un proveedor específico. La migración
`InitialCreate` usa dialecto SQL Server (`nvarchar`, `datetime2`, `decimal(18,2)`), por lo que
**no aplica a SQLite**. SQLite crea el esquema directo del modelo con `EnsureCreatedAsync`, que no
requiere migraciones. Así cada motor usa el mecanismo que le corresponde sin interferencias.

> Importante: las migraciones de esta carpeta son **exclusivas de SQL Server**. No ejecutar
> `dotnet ef database update` apuntando a SQLite.

## Notas de compatibilidad SQLite vs SQL Server

Puntos a verificar al operar en SQL Server (difieren de SQLite):
- **Precisión decimal**: SQL Server respeta `decimal(18,2)`; SQLite almacena como REAL. Vigilar
  redondeos en cálculos de puntos/sueldo.
- **Case sensitivity / collation**: SQLite es case-insensitive ASCII por defecto; en SQL Server
  depende del collation de `BD_SISTEMA_GESTION_BENEFICIOS_EMPRESAS`. Afecta búsquedas de texto.
