using GestionBeneficios.Domain.Entities;
using GestionBeneficios.Domain.Enums;
using GestionBeneficios.Infrastructure.Persistence;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata;

namespace GestionBeneficios.Infrastructure.Tests;

/// <summary>
/// Integridad referencial del modelo: claves foráneas declaradas, sin borrados en cascada sobre
/// el historial de negocio y sin columnas sombra. Usa SQLite en memoria con claves foráneas activas.
/// </summary>
public sealed class IntegridadReferencialTests : IDisposable
{
    private readonly SqliteConnection _conn;

    public IntegridadReferencialTests()
    {
        _conn = new SqliteConnection("Data Source=:memory:;Foreign Keys=True");
        _conn.Open();
        using var db = NuevoContexto();
        db.Database.EnsureCreated();
    }

    public void Dispose() => _conn.Dispose();

    private BeneficiosDbContext NuevoContexto() =>
        new(new DbContextOptionsBuilder<BeneficiosDbContext>().UseSqlite(_conn).Options);

    // ---------------------------------------------------------------------
    // Metadatos del modelo
    // ---------------------------------------------------------------------

    public static TheoryData<Type, string, Type> ClavesForaneasEsperadas => new()
    {
        { typeof(PuntoLote), nameof(PuntoLote.EmpresaId), typeof(EmpresaAsociada) },
        { typeof(PuntoLote), nameof(PuntoLote.ContratacionId), typeof(Contratacion) },
        { typeof(PuntoMovimiento), nameof(PuntoMovimiento.EmpresaId), typeof(EmpresaAsociada) },
        { typeof(PuntoMovimiento), nameof(PuntoMovimiento.CanjeId), typeof(Canje) },
        { typeof(PuntoMovimiento), nameof(PuntoMovimiento.LoteId), typeof(PuntoLote) },
        { typeof(CorreoEnviado), nameof(CorreoEnviado.PlantillaId), typeof(PlantillaCorreo) },
    };

    [Theory]
    [MemberData(nameof(ClavesForaneasEsperadas))]
    public void Existe_la_clave_foranea(Type dependiente, string columna, Type principal)
    {
        using var db = NuevoContexto();
        var fks = db.Model.FindEntityType(dependiente)!.GetForeignKeys();

        Assert.Contains(fks, fk =>
            fk.PrincipalEntityType.ClrType == principal &&
            fk.Properties.Count == 1 &&
            fk.Properties[0].Name == columna);
    }

    [Fact]
    public void Ninguna_FK_borra_en_cascada_salvo_el_detalle_de_carga()
    {
        using var db = NuevoContexto();
        var enCascada = db.Model.GetEntityTypes()
            .SelectMany(t => t.GetForeignKeys())
            .Where(fk => fk.DeleteBehavior == DeleteBehavior.Cascade)
            .Select(fk => $"{fk.DeclaringEntityType.ClrType.Name}.{fk.Properties[0].Name}")
            .ToList();

        Assert.Equal(new[] { $"{nameof(CargaMasivaDetalle)}.{nameof(CargaMasivaDetalle.CargaId)}" }, enCascada);
    }

    [Fact]
    public void PuntoMovimiento_no_tiene_columna_sombra_EmpresaAsociadaEmpresaId()
    {
        using var db = NuevoContexto();
        var props = db.Model.FindEntityType(typeof(PuntoMovimiento))!.GetProperties().Select(p => p.Name);

        Assert.DoesNotContain("EmpresaAsociadaEmpresaId", props);
    }

    // ---------------------------------------------------------------------
    // Comportamiento en la base de datos
    // ---------------------------------------------------------------------

    [Fact]
    public async Task Rechaza_movimiento_con_lote_inexistente()
    {
        var datos = await SembrarCadenaCompletaAsync();
        await using var db = NuevoContexto();
        db.PuntoMovimientos.Add(new PuntoMovimiento
        {
            EmpresaId = datos.EmpresaId,
            LoteId = 999_999,
            Tipo = TipoPuntoMovimiento.Ajuste,
            Puntos = 1,
            IdempotencyKey = "HUERFANO-LOTE"
        });

        await Assert.ThrowsAsync<DbUpdateException>(() => db.SaveChangesAsync());
    }

    [Fact]
    public async Task Rechaza_correo_con_plantilla_inexistente()
    {
        await using var db = NuevoContexto();
        db.CorreosEnviados.Add(new CorreoEnviado
        {
            PlantillaId = 999_999,
            Destinatario = "x@example.invalid",
            Asunto = "a",
            CuerpoHtml = "b"
        });

        await Assert.ThrowsAsync<DbUpdateException>(() => db.SaveChangesAsync());
    }

    [Fact]
    public async Task No_permite_borrar_empresa_con_historial()
    {
        var datos = await SembrarCadenaCompletaAsync();
        await using var db = NuevoContexto();
        var empresa = await db.Empresas.SingleAsync(e => e.EmpresaId == datos.EmpresaId);
        db.Empresas.Remove(empresa);

        await Assert.ThrowsAsync<DbUpdateException>(() => db.SaveChangesAsync());

        await using var verificacion = NuevoContexto();
        Assert.Equal(1, await verificacion.Canjes.CountAsync());
        Assert.Equal(1, await verificacion.Contrataciones.CountAsync());
    }

    [Fact]
    public async Task Cadena_completa_valida_se_guarda()
    {
        var datos = await SembrarCadenaCompletaAsync();

        await using var db = NuevoContexto();
        Assert.Equal(2, await db.PuntoMovimientos.CountAsync(m => m.EmpresaId == datos.EmpresaId));
        Assert.Equal(1, await db.CorreosEnviados.CountAsync());
    }

    private sealed record Sembrado(int EmpresaId);

    /// <summary>Contratación, lote, acumulación, canje con su movimiento y un correo con plantilla.</summary>
    private async Task<Sembrado> SembrarCadenaCompletaAsync()
    {
        await using var db = NuevoContexto();

        var empresa = new EmpresaAsociada { CrmEmpresaId = "CRM-1", Ruc = "20100000001", RazonSocial = "Empresa Prueba" };
        var alumno = new Alumno { CodigoAlumno = "A1", Nombres = "Ana", Apellidos = "Prueba" };
        var beneficio = new Beneficio { Nombre = "Curso", CostoPuntos = 100 };
        var plantilla = new PlantillaCorreo { Codigo = "PRUEBA", Asunto = "a", CuerpoHtml = "b" };
        db.AddRange(empresa, alumno, beneficio, plantilla);
        await db.SaveChangesAsync();

        var contratacion = new Contratacion
        {
            EmpresaId = empresa.EmpresaId,
            AlumnoId = alumno.AlumnoId,
            Anio = 2026,
            MesContratacion = 3,
            FechaInicio = new DateOnly(2026, 1, 1),
            FechaFin = new DateOnly(2026, 3, 31),
            Sueldo = 1300,
            PuntosGenerados = 3900
        };
        db.Contrataciones.Add(contratacion);
        await db.SaveChangesAsync();

        var lote = new PuntoLote
        {
            EmpresaId = empresa.EmpresaId,
            ContratacionId = contratacion.ContratacionId,
            PuntosOriginales = 3900,
            PuntosDisponibles = 3800,
            FechaVencimiento = new DateOnly(2026, 3, 31)
        };
        db.PuntoLotes.Add(lote);
        await db.SaveChangesAsync();

        var canje = new Canje
        {
            EmpresaId = empresa.EmpresaId,
            BeneficioId = beneficio.BeneficioId,
            PuntosUsados = 100,
            IdempotencyKey = "CANJE-1"
        };
        db.Canjes.Add(canje);
        await db.SaveChangesAsync();

        db.PuntoMovimientos.AddRange(
            new PuntoMovimiento
            {
                EmpresaId = empresa.EmpresaId,
                ContratacionId = contratacion.ContratacionId,
                LoteId = lote.LoteId,
                Tipo = TipoPuntoMovimiento.Acumulacion,
                Puntos = 3900,
                IdempotencyKey = $"ACUM-{contratacion.ContratacionId}"
            },
            new PuntoMovimiento
            {
                EmpresaId = empresa.EmpresaId,
                CanjeId = canje.CanjeId,
                LoteId = lote.LoteId,
                Tipo = TipoPuntoMovimiento.Canje,
                Puntos = 100,
                Estado = EstadoPuntoMovimiento.Consumido,
                IdempotencyKey = $"CANJE-{canje.CanjeId}-LOTE-{lote.LoteId}"
            });
        db.CorreosEnviados.Add(new CorreoEnviado
        {
            PlantillaId = plantilla.PlantillaId,
            Destinatario = "empresa@example.invalid",
            Asunto = "a",
            CuerpoHtml = "b"
        });
        await db.SaveChangesAsync();

        return new Sembrado(empresa.EmpresaId);
    }
}
