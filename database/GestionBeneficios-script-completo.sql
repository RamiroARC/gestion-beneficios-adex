/* =============================================================================
   SISTEMA DE GESTIÓN DE BENEFICIOS ADEX
   Script completo de base de datos — Transact-SQL (SQL Server)

   Versión del esquema : migración 20261207150107_AgregarClavesForaneas
   Motor               : SQL Server 2019 o superior (validado contra el dialecto de SQL Server 2022)
   Generado desde      : modelo Entity Framework Core 10 de la aplicación (dotnet ef dbcontext script)

   CONTENIDO
     1. Validación de base vacía
     2. Tablas con claves primarias (PK) y claves foráneas (FK)      — 14 tablas, 13 FK
     3. Índices (únicos y de consulta)                                 — 27 índices
     4. Datos iniciales (catálogos)                                    — 4 plantillas, 3 beneficios,
                                                                         2 parámetros de configuración

   OBJETOS NO INCLUIDOS (no existen en la implementación)
     La aplicación no usa vistas, procedimientos almacenados, funciones, triggers,
     secuencias ni restricciones CHECK. Toda la lógica de negocio está en la capa
     de aplicación (.NET). Los valores por defecto (fechas de creación, estados
     iniciales) los asigna la aplicación al insertar.

   INTEGRIDAD REFERENCIAL
     Todas las FK usan ON DELETE NO ACTION (no se puede borrar un registro que tenga
     historial asociado), excepto CargaMasivaDetalle -> CargaMasiva (ON DELETE CASCADE).

   CÓMO EJECUTARLO
     1. Crear (o elegir) una base de datos VACÍA.
     2. Abrir este archivo en SQL Server Management Studio y seleccionar esa base.
     3. Ejecutar el script completo (F5). Si la base ya tiene las tablas, el script
        se detiene en el paso 1 sin modificar nada.

   NOTA: la aplicación también puede crear este esquema por sí misma al arrancar
   (migraciones de EF Core). Si se crea la base con este script y luego se apunta la
   aplicación a ella, ver la nota final sobre __EFMigrationsHistory.
   ============================================================================= */

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

/* =============================================================================
   1. VALIDACIÓN: la base debe estar vacía
   ============================================================================= */
IF OBJECT_ID(N'[dbo].[EmpresaAsociada]', N'U') IS NOT NULL
BEGIN
    RAISERROR(N'La base de datos ya contiene las tablas del sistema. Ejecutar este script sobre una base vacía.', 16, 1);
    SET NOEXEC ON;  -- evita que se ejecuten los lotes siguientes
END;
GO

/* =============================================================================
   2. TABLAS
   ============================================================================= */

-- -----------------------------------------------------------------------------
-- Alumno: alumnos contratados por empresas asociadas (alta manual, carga masiva
-- o sincronización con el CRM de alumnos).
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[Alumno] (
    [AlumnoId]        int            NOT NULL IDENTITY(1,1),
    [CodigoAlumno]    nvarchar(50)   NOT NULL,
    [CrmAlumnoCodigo] nvarchar(50)   NULL,
    [Dni]             nvarchar(20)   NULL,
    [Nombres]         nvarchar(120)  NOT NULL,
    [Apellidos]       nvarchar(120)  NOT NULL,
    [Carrera]         nvarchar(max)  NULL,
    [Ciclo]           nvarchar(max)  NULL,
    [Telefono]        nvarchar(max)  NULL,
    [Correo]          nvarchar(max)  NULL,
    [EmailPersonal]   nvarchar(250)  NULL,
    [Modalidad]       nvarchar(100)  NULL,
    [FechaNacimiento] datetime2      NULL,
    [Denominacion]    nvarchar(200)  NULL,
    [UltimaSyncUtc]   datetime2      NULL,
    [CreadoUtc]       datetime2      NOT NULL,
    CONSTRAINT [PK_Alumno] PRIMARY KEY ([AlumnoId])
);
GO

-- -----------------------------------------------------------------------------
-- Auditoria: registro de operaciones de escritura (usuario, acción, entidad,
-- valores anterior y nuevo en JSON).
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[Auditoria] (
    [AuditoriaId]   bigint         NOT NULL IDENTITY(1,1),
    [Usuario]       nvarchar(max)  NOT NULL,
    [FechaUtc]      datetime2      NOT NULL,
    [Accion]        nvarchar(max)  NOT NULL,
    [Entidad]       nvarchar(450)  NOT NULL,
    [EntidadId]     nvarchar(max)  NULL,
    [ValorAnterior] nvarchar(max)  NULL,
    [ValorNuevo]    nvarchar(max)  NULL,
    CONSTRAINT [PK_Auditoria] PRIMARY KEY ([AuditoriaId])
);
GO

-- -----------------------------------------------------------------------------
-- Beneficio: catálogo de beneficios canjeables por puntos.
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[Beneficio] (
    [BeneficioId] int            NOT NULL IDENTITY(1,1),
    [Nombre]      nvarchar(200)  NOT NULL,
    [Descripcion] nvarchar(max)  NULL,
    [Tipo]        nvarchar(max)  NULL,
    [CostoPuntos] decimal(18,2)  NOT NULL,
    [Activo]      bit            NOT NULL,
    CONSTRAINT [PK_Beneficio] PRIMARY KEY ([BeneficioId])
);
GO

-- -----------------------------------------------------------------------------
-- CargaMasiva: cabecera de una importación desde Excel.
-- Estado: 1=Validando, 2=Previsualizacion, 3=Procesando, 4=Completada,
--         5=CompletadaConErrores, 6=Fallida
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[CargaMasiva] (
    [CargaId]         int            NOT NULL IDENTITY(1,1),
    [NombreArchivo]   nvarchar(max)  NOT NULL,
    [Usuario]         nvarchar(max)  NOT NULL,
    [Estado]          int            NOT NULL,
    [TotalFilas]      int            NOT NULL,
    [FilasValidas]    int            NOT NULL,
    [FilasInvalidas]  int            NOT NULL,
    [FilasProcesadas] int            NOT NULL,
    [CreadoUtc]       datetime2      NOT NULL,
    [CompletadoUtc]   datetime2      NULL,
    CONSTRAINT [PK_CargaMasiva] PRIMARY KEY ([CargaId])
);
GO

-- -----------------------------------------------------------------------------
-- ConfiguracionSistema: parámetros clave/valor del sistema.
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[ConfiguracionSistema] (
    [ConfiguracionId] int            NOT NULL IDENTITY(1,1),
    [Clave]           nvarchar(450)  NOT NULL,
    [Valor]           nvarchar(max)  NOT NULL,
    [Descripcion]     nvarchar(max)  NULL,
    CONSTRAINT [PK_ConfiguracionSistema] PRIMARY KEY ([ConfiguracionId])
);
GO

-- -----------------------------------------------------------------------------
-- EmpresaAsociada: empresas asociadas a ADEX, sincronizadas desde el CRM de
-- empresas. Es la titular de los puntos.
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[EmpresaAsociada] (
    [EmpresaId]          int            NOT NULL IDENTITY(1,1),
    [CrmEmpresaId]       nvarchar(64)   NOT NULL,
    [Ruc]                nvarchar(20)   NOT NULL,
    [RazonSocial]        nvarchar(250)  NOT NULL,
    [Categoria]          nvarchar(max)  NULL,
    [Activo]             bit            NOT NULL,
    [UltimaSyncUtc]      datetime2      NOT NULL,
    [Correo]             nvarchar(250)  NULL,
    [Telefono]           nvarchar(50)   NULL,
    [PaginaWeb]          nvarchar(250)  NULL,
    [EjecutivoComercial] nvarchar(200)  NULL,
    [Promotor]           nvarchar(200)  NULL,
    [Gerencia]           nvarchar(200)  NULL,
    [Comite]             nvarchar(200)  NULL,
    [EstadoCrm]          nvarchar(100)  NULL,
    [FechaAltaCrm]       nvarchar(50)   NULL,
    [CrmCreatedOn]       datetime2      NULL,
    CONSTRAINT [PK_EmpresaAsociada] PRIMARY KEY ([EmpresaId])
);
GO

-- -----------------------------------------------------------------------------
-- PlantillaCorreo: plantillas HTML de las comunicaciones automáticas.
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[PlantillaCorreo] (
    [PlantillaId] int            NOT NULL IDENTITY(1,1),
    [Codigo]      nvarchar(80)   NOT NULL,
    [Asunto]      nvarchar(max)  NOT NULL,
    [CuerpoHtml]  nvarchar(max)  NOT NULL,
    [Variables]   nvarchar(max)  NULL,
    [Activo]      bit            NOT NULL,
    CONSTRAINT [PK_PlantillaCorreo] PRIMARY KEY ([PlantillaId])
);
GO

-- -----------------------------------------------------------------------------
-- Sectorista: sectorista ADEX que puede asignarse a una contratación.
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[Sectorista] (
    [SectoristaId] int            NOT NULL IDENTITY(1,1),
    [Nombre]       nvarchar(max)  NOT NULL,
    [Correo]       nvarchar(max)  NULL,
    [Activo]       bit            NOT NULL,
    CONSTRAINT [PK_Sectorista] PRIMARY KEY ([SectoristaId])
);
GO

-- -----------------------------------------------------------------------------
-- CargaMasivaDetalle: una fila del Excel importado (datos crudos y validación).
-- Única FK con borrado en cascada: el detalle no existe sin su carga.
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[CargaMasivaDetalle] (
    [DetalleId]   bigint         NOT NULL IDENTITY(1,1),
    [CargaId]     int            NOT NULL,
    [NumeroFila]  int            NOT NULL,
    [PayloadJson] nvarchar(max)  NOT NULL,
    [EsValido]    bit            NOT NULL,
    [Errores]     nvarchar(max)  NULL,
    [Procesado]   bit            NOT NULL,
    CONSTRAINT [PK_CargaMasivaDetalle] PRIMARY KEY ([DetalleId]),
    CONSTRAINT [FK_CargaMasivaDetalle_CargaMasiva_CargaId]
        FOREIGN KEY ([CargaId]) REFERENCES [dbo].[CargaMasiva] ([CargaId]) ON DELETE CASCADE
);
GO

-- -----------------------------------------------------------------------------
-- Canje: canje de un beneficio por una empresa. Descuenta puntos de sus lotes.
-- Estado: 1=Procesado, 2=Solicitado, 3=Aprobado, 4=Rechazado
-- IdempotencyKey: evita registrar dos veces el mismo canje.
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[Canje] (
    [CanjeId]           int            NOT NULL IDENTITY(1,1),
    [EmpresaId]         int            NOT NULL,
    [BeneficioId]       int            NOT NULL,
    [PuntosUsados]      decimal(18,2)  NOT NULL,
    [Estado]            int            NOT NULL,
    [FechaSolicitudUtc] datetime2      NOT NULL,
    [FechaProcesoUtc]   datetime2      NULL,
    [IdempotencyKey]    nvarchar(120)  NOT NULL,
    [SolicitadoPor]     nvarchar(max)  NULL,
    CONSTRAINT [PK_Canje] PRIMARY KEY ([CanjeId]),
    CONSTRAINT [FK_Canje_Beneficio_BeneficioId]
        FOREIGN KEY ([BeneficioId]) REFERENCES [dbo].[Beneficio] ([BeneficioId]),
    CONSTRAINT [FK_Canje_EmpresaAsociada_EmpresaId]
        FOREIGN KEY ([EmpresaId]) REFERENCES [dbo].[EmpresaAsociada] ([EmpresaId])
);
GO

-- -----------------------------------------------------------------------------
-- CorreoEnviado: cola e historial de correos.
-- Estado: 1=Pendiente, 2=Enviado, 3=Error
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[CorreoEnviado] (
    [CorreoId]     bigint         NOT NULL IDENTITY(1,1),
    [PlantillaId]  int            NULL,
    [Destinatario] nvarchar(max)  NOT NULL,
    [Asunto]       nvarchar(max)  NOT NULL,
    [CuerpoHtml]   nvarchar(max)  NOT NULL,
    [Estado]       int            NOT NULL,
    [Intentos]     int            NOT NULL,
    [Error]        nvarchar(max)  NULL,
    [CreadoUtc]    datetime2      NOT NULL,
    [EnviadoUtc]   datetime2      NULL,
    CONSTRAINT [PK_CorreoEnviado] PRIMARY KEY ([CorreoId]),
    CONSTRAINT [FK_CorreoEnviado_PlantillaCorreo_PlantillaId]
        FOREIGN KEY ([PlantillaId]) REFERENCES [dbo].[PlantillaCorreo] ([PlantillaId])
);
GO

-- -----------------------------------------------------------------------------
-- Contratacion: vínculo empresa–alumno con periodo y sueldo; origina los puntos.
-- Estado: 1=Vigente, 2=Vencida, 3=Anulada
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[Contratacion] (
    [ContratacionId]   int            NOT NULL IDENTITY(1,1),
    [EmpresaId]        int            NOT NULL,
    [AlumnoId]         int            NOT NULL,
    [SectoristaId]     int            NULL,
    [Anio]             int            NOT NULL,
    [Categoria]        nvarchar(max)  NULL,
    [PerfilSolicitado] nvarchar(max)  NULL,
    [MesContratacion]  int            NOT NULL,
    [FechaInicio]      date           NOT NULL,
    [FechaFin]         date           NOT NULL,
    [Sueldo]           decimal(18,2)  NOT NULL,
    [Estado]           int            NOT NULL,
    [PuntosGenerados]  decimal(18,2)  NOT NULL,
    [CreadoUtc]        datetime2      NOT NULL,
    [ActualizadoUtc]   datetime2      NULL,
    CONSTRAINT [PK_Contratacion] PRIMARY KEY ([ContratacionId]),
    CONSTRAINT [FK_Contratacion_Alumno_AlumnoId]
        FOREIGN KEY ([AlumnoId]) REFERENCES [dbo].[Alumno] ([AlumnoId]),
    CONSTRAINT [FK_Contratacion_EmpresaAsociada_EmpresaId]
        FOREIGN KEY ([EmpresaId]) REFERENCES [dbo].[EmpresaAsociada] ([EmpresaId]),
    CONSTRAINT [FK_Contratacion_Sectorista_SectoristaId]
        FOREIGN KEY ([SectoristaId]) REFERENCES [dbo].[Sectorista] ([SectoristaId])
);
GO

-- -----------------------------------------------------------------------------
-- PuntoLote: saldo de puntos generado por una contratación, con vencimiento.
-- Los canjes consumen lotes en orden de vencimiento (FIFO).
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[PuntoLote] (
    [LoteId]            int            NOT NULL IDENTITY(1,1),
    [EmpresaId]         int            NOT NULL,
    [ContratacionId]    int            NOT NULL,
    [PuntosOriginales]  decimal(18,2)  NOT NULL,
    [PuntosDisponibles] decimal(18,2)  NOT NULL,
    [FechaVencimiento]  date           NOT NULL,
    [CreadoUtc]         datetime2      NOT NULL,
    CONSTRAINT [PK_PuntoLote] PRIMARY KEY ([LoteId]),
    CONSTRAINT [FK_PuntoLote_Contratacion_ContratacionId]
        FOREIGN KEY ([ContratacionId]) REFERENCES [dbo].[Contratacion] ([ContratacionId]),
    CONSTRAINT [FK_PuntoLote_EmpresaAsociada_EmpresaId]
        FOREIGN KEY ([EmpresaId]) REFERENCES [dbo].[EmpresaAsociada] ([EmpresaId])
);
GO

-- -----------------------------------------------------------------------------
-- PuntoMovimiento: libro mayor (ledger) de movimientos de puntos, solo inserción.
-- Tipo:   1=Acumulacion, 2=Canje, 3=Vencimiento, 4=Ajuste
-- Estado: 1=Disponible, 2=Reservado, 3=Consumido, 4=Vencido
-- IdempotencyKey: ACUM-{contratación}, CANJE-{canje}-LOTE-{lote}, VENC-{lote}-{yyyyMMdd}
-- -----------------------------------------------------------------------------
CREATE TABLE [dbo].[PuntoMovimiento] (
    [MovimientoId]       bigint         NOT NULL IDENTITY(1,1),
    [EmpresaId]          int            NOT NULL,
    [ContratacionId]     int            NULL,
    [CanjeId]            int            NULL,
    [LoteId]             int            NULL,
    [Tipo]               int            NOT NULL,
    [Puntos]             decimal(18,2)  NOT NULL,
    [FechaMovimientoUtc] datetime2      NOT NULL,
    [FechaVencimiento]   date           NULL,
    [Estado]             int            NOT NULL,
    [IdempotencyKey]     nvarchar(120)  NOT NULL,
    [Observacion]        nvarchar(max)  NULL,
    CONSTRAINT [PK_PuntoMovimiento] PRIMARY KEY ([MovimientoId]),
    CONSTRAINT [FK_PuntoMovimiento_Canje_CanjeId]
        FOREIGN KEY ([CanjeId]) REFERENCES [dbo].[Canje] ([CanjeId]),
    CONSTRAINT [FK_PuntoMovimiento_Contratacion_ContratacionId]
        FOREIGN KEY ([ContratacionId]) REFERENCES [dbo].[Contratacion] ([ContratacionId]),
    CONSTRAINT [FK_PuntoMovimiento_EmpresaAsociada_EmpresaId]
        FOREIGN KEY ([EmpresaId]) REFERENCES [dbo].[EmpresaAsociada] ([EmpresaId]),
    CONSTRAINT [FK_PuntoMovimiento_PuntoLote_LoteId]
        FOREIGN KEY ([LoteId]) REFERENCES [dbo].[PuntoLote] ([LoteId])
);
GO

/* =============================================================================
   3. ÍNDICES
   ============================================================================= */

-- Alumno
CREATE UNIQUE INDEX [IX_Alumno_CodigoAlumno]    ON [dbo].[Alumno] ([CodigoAlumno]);
CREATE        INDEX [IX_Alumno_CrmAlumnoCodigo] ON [dbo].[Alumno] ([CrmAlumnoCodigo]);
CREATE        INDEX [IX_Alumno_Dni]             ON [dbo].[Alumno] ([Dni]);
GO

-- Auditoria
CREATE INDEX [IX_Auditoria_Entidad_FechaUtc] ON [dbo].[Auditoria] ([Entidad], [FechaUtc]);
GO

-- Canje
CREATE        INDEX [IX_Canje_BeneficioId]    ON [dbo].[Canje] ([BeneficioId]);
CREATE        INDEX [IX_Canje_EmpresaId]      ON [dbo].[Canje] ([EmpresaId]);
CREATE UNIQUE INDEX [IX_Canje_IdempotencyKey] ON [dbo].[Canje] ([IdempotencyKey]);
GO

-- CargaMasivaDetalle
CREATE INDEX [IX_CargaMasivaDetalle_CargaId] ON [dbo].[CargaMasivaDetalle] ([CargaId]);
GO

-- ConfiguracionSistema
CREATE UNIQUE INDEX [IX_ConfiguracionSistema_Clave] ON [dbo].[ConfiguracionSistema] ([Clave]);
GO

-- Contratacion
CREATE INDEX [IX_Contratacion_AlumnoId_FechaInicio]  ON [dbo].[Contratacion] ([AlumnoId], [FechaInicio]);
CREATE INDEX [IX_Contratacion_EmpresaId_FechaInicio] ON [dbo].[Contratacion] ([EmpresaId], [FechaInicio]);
CREATE INDEX [IX_Contratacion_Estado]                ON [dbo].[Contratacion] ([Estado]);
CREATE INDEX [IX_Contratacion_FechaFin]              ON [dbo].[Contratacion] ([FechaFin]);
CREATE INDEX [IX_Contratacion_SectoristaId]          ON [dbo].[Contratacion] ([SectoristaId]);
GO

-- CorreoEnviado
CREATE INDEX [IX_CorreoEnviado_Estado]      ON [dbo].[CorreoEnviado] ([Estado]);
CREATE INDEX [IX_CorreoEnviado_PlantillaId] ON [dbo].[CorreoEnviado] ([PlantillaId]);
GO

-- EmpresaAsociada
CREATE UNIQUE INDEX [IX_EmpresaAsociada_CrmEmpresaId] ON [dbo].[EmpresaAsociada] ([CrmEmpresaId]);
CREATE        INDEX [IX_EmpresaAsociada_RazonSocial]  ON [dbo].[EmpresaAsociada] ([RazonSocial]);
CREATE UNIQUE INDEX [IX_EmpresaAsociada_Ruc]          ON [dbo].[EmpresaAsociada] ([Ruc]);
GO

-- PlantillaCorreo
CREATE UNIQUE INDEX [IX_PlantillaCorreo_Codigo] ON [dbo].[PlantillaCorreo] ([Codigo]);
GO

-- PuntoLote
CREATE INDEX [IX_PuntoLote_ContratacionId]           ON [dbo].[PuntoLote] ([ContratacionId]);
CREATE INDEX [IX_PuntoLote_EmpresaId_FechaVencimiento] ON [dbo].[PuntoLote] ([EmpresaId], [FechaVencimiento]);
GO

-- PuntoMovimiento
CREATE        INDEX [IX_PuntoMovimiento_CanjeId]                         ON [dbo].[PuntoMovimiento] ([CanjeId]);
CREATE        INDEX [IX_PuntoMovimiento_ContratacionId]                  ON [dbo].[PuntoMovimiento] ([ContratacionId]);
CREATE        INDEX [IX_PuntoMovimiento_EmpresaId_Estado_FechaVencimiento] ON [dbo].[PuntoMovimiento] ([EmpresaId], [Estado], [FechaVencimiento]);
CREATE UNIQUE INDEX [IX_PuntoMovimiento_IdempotencyKey]                  ON [dbo].[PuntoMovimiento] ([IdempotencyKey]);
CREATE        INDEX [IX_PuntoMovimiento_LoteId]                          ON [dbo].[PuntoMovimiento] ([LoteId]);
GO

/* =============================================================================
   4. DATOS INICIALES (catálogos)
   Son los mismos que la aplicación crea en su primer arranque. No incluye datos
   de empresas, alumnos ni movimientos: las empresas se sincronizan desde el CRM.
   ============================================================================= */
SET XACT_ABORT ON;
BEGIN TRANSACTION;

-- Plantillas de correo
INSERT INTO [dbo].[PlantillaCorreo] ([Codigo], [Asunto], [CuerpoHtml], [Variables], [Activo]) VALUES
(N'PUNTOS_ACUMULADOS',
 N'Acumulación de puntos',
 N'<p>Empresa {{Empresa}} acumuló {{Puntos}} puntos. Vencen el {{FechaVencimiento}}. Saldo: {{SaldoDisponible}}</p>',
 N'Empresa,Puntos,FechaVencimiento,SaldoDisponible',
 1),
(N'CANJE_CONFIRMADO',
 N'{Codigo} - {Empresa}',
 N'<p>Estimado usuario,</p><p>Se confirma el canje de {Empresa},</p><p>Por: {Puntos}</p><p>Saldo: {SaldoDisponible}</p><p>Atentamente,<br>Sistema de Gestión de Beneficios</p>',
 N'Codigo,Empresa,Beneficio,Puntos,SaldoDisponible',
 1),
(N'PUNTOS_POR_VENCER',
 N'Puntos próximos a vencer',
 N'<p>{{Empresa}}: tiene {{Puntos}} puntos que vencen el {{FechaVencimiento}}.</p>',
 N'Empresa,Puntos,FechaVencimiento',
 1),
(N'INFORMACION_BENEFICIOS',
 N'Beneficios disponibles para tu empresa',
 N'<p>Estimado(a) {{Empresa}}, estos son los beneficios disponibles:</p>{{Beneficios}}<p>Saldo de puntos disponible: {{SaldoDisponible}}</p>',
 N'Empresa,Beneficios,SaldoDisponible',
 1);

-- Beneficios
INSERT INTO [dbo].[Beneficio] ([Nombre], [Descripcion], [Tipo], [CostoPuntos], [Activo]) VALUES
(N'Curso Global Learning',           N'Pendiente catálogo definitivo', N'Curso',           500.00,  1),
(N'Diplomado Global Learning',       NULL,                             N'Diplomado',       2000.00, 1),
(N'Especialización Global Learning', NULL,                             N'Especializacion', 3500.00, 1);

-- Configuración del sistema
INSERT INTO [dbo].[ConfiguracionSistema] ([Clave], [Valor], [Descripcion]) VALUES
(N'RecordatorioDias', N'30,15,7',              N'Días antes del vencimiento'),
(N'EmailRemitente',   N'noreply@adex.example', N'Remitente provisional');

COMMIT TRANSACTION;
GO

SET NOEXEC OFF;
GO

/* =============================================================================
   NOTA FINAL — uso con la aplicación
   Este script crea el esquema "limpio", sin la tabla interna de EF Core
   __EFMigrationsHistory. Si después se conecta la aplicación a esta base, la
   aplicación intentará aplicar sus migraciones y fallará porque las tablas ya
   existen. Para evitarlo, registrar las migraciones como aplicadas:

   CREATE TABLE [dbo].[__EFMigrationsHistory] (
       [MigrationId]    nvarchar(150) NOT NULL,
       [ProductVersion] nvarchar(32)  NOT NULL,
       CONSTRAINT [PK___EFMigrationsHistory] PRIMARY KEY ([MigrationId])
   );
   INSERT INTO [dbo].[__EFMigrationsHistory] ([MigrationId], [ProductVersion]) VALUES
   (N'20260923020343_InitialCreate',          N'10.0.11'),
   (N'20261207150107_AgregarClavesForaneas',  N'10.0.11');
   ============================================================================= */
