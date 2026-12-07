/* =============================================================================
   Sistema de Gestión de Beneficios ADEX
   Verificación PREVIA a la migración 20261207150107_AgregarClavesForaneas

   SOLO LECTURA: este script no modifica datos ni esquema.

   Qué hace
     Cuenta, para cada clave foránea que agrega la migración, los registros cuyo
     valor no existe en la tabla referenciada ("huérfanos"). Si hay huérfanos, la
     migración no puede crear la FK y la API no arranca tras el despliegue.

   Cómo usarlo
     1. Conectarse con SSMS a la base BD_SISTEMA_GESTION_BENEFICIOS_EMPRESAS.
     2. Ejecutar todo el script.
     3. Resultado esperado: TotalHuerfanos = 0 en TODAS las filas.
        - Si todas son 0: se puede desplegar.
        - Si alguna es > 0: NO desplegar. Ejecutar la sección "Detalle" de esa
          relación y enviar el resultado al equipo de desarrollo.

   Nota: la migración también recrea sin borrado en cascada las FK existentes de
   Canje y Contratacion; esas ya tienen integridad garantizada y no se verifican.
   ============================================================================= */

SET NOCOUNT ON;

SELECT Relacion, TotalHuerfanos
FROM (
    SELECT 1 AS Orden, N'PuntoLote.EmpresaId -> EmpresaAsociada' AS Relacion,
           COUNT(*) AS TotalHuerfanos
    FROM dbo.PuntoLote AS d
    WHERE NOT EXISTS (SELECT 1 FROM dbo.EmpresaAsociada AS p WHERE p.EmpresaId = d.EmpresaId)

    UNION ALL
    SELECT 2, N'PuntoLote.ContratacionId -> Contratacion', COUNT(*)
    FROM dbo.PuntoLote AS d
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Contratacion AS p WHERE p.ContratacionId = d.ContratacionId)

    UNION ALL
    SELECT 3, N'PuntoMovimiento.EmpresaId -> EmpresaAsociada', COUNT(*)
    FROM dbo.PuntoMovimiento AS d
    WHERE NOT EXISTS (SELECT 1 FROM dbo.EmpresaAsociada AS p WHERE p.EmpresaId = d.EmpresaId)

    UNION ALL
    SELECT 4, N'PuntoMovimiento.CanjeId -> Canje', COUNT(*)
    FROM dbo.PuntoMovimiento AS d
    WHERE d.CanjeId IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM dbo.Canje AS p WHERE p.CanjeId = d.CanjeId)

    UNION ALL
    SELECT 5, N'PuntoMovimiento.LoteId -> PuntoLote', COUNT(*)
    FROM dbo.PuntoMovimiento AS d
    WHERE d.LoteId IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM dbo.PuntoLote AS p WHERE p.LoteId = d.LoteId)

    UNION ALL
    SELECT 6, N'CorreoEnviado.PlantillaId -> PlantillaCorreo', COUNT(*)
    FROM dbo.CorreoEnviado AS d
    WHERE d.PlantillaId IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM dbo.PlantillaCorreo AS p WHERE p.PlantillaId = d.PlantillaId)
) AS r
ORDER BY Orden;

/* -----------------------------------------------------------------------------
   Detalle (ejecutar SOLO la consulta de la relación que tenga huérfanos)
   -----------------------------------------------------------------------------

-- 1. PuntoLote sin empresa
SELECT d.LoteId, d.EmpresaId, d.ContratacionId, d.PuntosDisponibles, d.FechaVencimiento
FROM dbo.PuntoLote AS d
WHERE NOT EXISTS (SELECT 1 FROM dbo.EmpresaAsociada AS p WHERE p.EmpresaId = d.EmpresaId);

-- 2. PuntoLote sin contratación
SELECT d.LoteId, d.EmpresaId, d.ContratacionId, d.PuntosDisponibles, d.FechaVencimiento
FROM dbo.PuntoLote AS d
WHERE NOT EXISTS (SELECT 1 FROM dbo.Contratacion AS p WHERE p.ContratacionId = d.ContratacionId);

-- 3. PuntoMovimiento sin empresa
SELECT d.MovimientoId, d.EmpresaId, d.Tipo, d.Puntos, d.FechaMovimientoUtc, d.IdempotencyKey
FROM dbo.PuntoMovimiento AS d
WHERE NOT EXISTS (SELECT 1 FROM dbo.EmpresaAsociada AS p WHERE p.EmpresaId = d.EmpresaId);

-- 4. PuntoMovimiento con canje inexistente
SELECT d.MovimientoId, d.EmpresaId, d.CanjeId, d.Tipo, d.Puntos, d.IdempotencyKey
FROM dbo.PuntoMovimiento AS d
WHERE d.CanjeId IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM dbo.Canje AS p WHERE p.CanjeId = d.CanjeId);

-- 5. PuntoMovimiento con lote inexistente
SELECT d.MovimientoId, d.EmpresaId, d.LoteId, d.Tipo, d.Puntos, d.IdempotencyKey
FROM dbo.PuntoMovimiento AS d
WHERE d.LoteId IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM dbo.PuntoLote AS p WHERE p.LoteId = d.LoteId);

-- 6. CorreoEnviado con plantilla inexistente
SELECT d.CorreoId, d.PlantillaId, d.Destinatario, d.Estado, d.CreadoUtc
FROM dbo.CorreoEnviado AS d
WHERE d.PlantillaId IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM dbo.PlantillaCorreo AS p WHERE p.PlantillaId = d.PlantillaId);
----------------------------------------------------------------------------- */
