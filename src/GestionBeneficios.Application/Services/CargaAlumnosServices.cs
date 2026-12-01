using System.Text.Json;
using ClosedXML.Excel;
using GestionBeneficios.Application.Abstractions;
using GestionBeneficios.Application.DTOs;
using GestionBeneficios.Domain.Entities;

namespace GestionBeneficios.Application.Services;

/// <summary>
/// Carga masiva exclusiva de alumnos (columnas: Dni, CodigoAlumno, NombreCompleto, Carrera).
/// Los alumnos que ya existen no se modifican: se informan en el resultado.
/// </summary>
public class CargaAlumnosAppService(
    IAlumnoDao alumnos,
    IUnitOfWork uow,
    IAuditoriaDao auditoria,
    ICurrentUser user)
{
    private static readonly string[] Required = ["dni", "codigoalumno", "nombrecompleto"];

    public async Task<AlumnoCargaResultadoDto> CargarAsync(Stream stream, string fileName, CancellationToken ct = default)
    {
        if (!fileName.EndsWith(".xlsx", StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("Solo se aceptan archivos .xlsx");

        using var workbook = new XLWorkbook(stream);
        var sheet = workbook.Worksheets.First();
        var headers = sheet.Row(1).CellsUsed().Select(c => c.GetString().Trim().ToLowerInvariant()).ToList();
        foreach (var col in Required)
        {
            if (!headers.Contains(col))
                throw new InvalidOperationException($"Falta la columna obligatoria: {col}");
        }

        var filas = new List<AlumnoCargaFilaDto>();
        var vistosDni = new HashSet<string>();
        var vistosCodigo = new HashSet<string>();
        var lastRow = sheet.LastRowUsed()?.RowNumber() ?? 1;

        for (var r = 2; r <= lastRow; r++)
        {
            var row = sheet.Row(r);
            if (row.IsEmpty()) continue;

            var dni = NormalizarDni(Cell(row, headers, "dni"));
            var codigo = Cell(row, headers, "codigoalumno");
            if (string.IsNullOrWhiteSpace(codigo)) codigo = dni;
            var nombreCompleto = string.Join(' ', Cell(row, headers, "nombrecompleto")
                .Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries));
            var carrera = Cell(row, headers, "carrera");
            var carreraValor = string.IsNullOrWhiteSpace(carrera) ? null : carrera;

            AlumnoCargaFilaDto Fila(string estado, string? mensaje) =>
                new(r, dni, codigo, nombreCompleto, carreraValor, estado, mensaje);

            if (string.IsNullOrWhiteSpace(dni)) { filas.Add(Fila("Error", "DNI obligatorio")); continue; }
            if (dni.Length > 20 || codigo.Length > 50) { filas.Add(Fila("Error", "DNI o código exceden la longitud permitida")); continue; }

            var (nombres, apellidos) = SepararNombre(nombreCompleto);
            if (nombres is null)
            {
                filas.Add(Fila("Error", "NombreCompleto debe incluir nombres y apellido"));
                continue;
            }

            if (!vistosDni.Add(dni) || !vistosCodigo.Add(codigo))
            {
                filas.Add(Fila("Error", "Duplicado dentro del archivo"));
                continue;
            }

            var existente = await alumnos.GetByCodigoAsync(codigo, ct)
                ?? await alumnos.GetByDniAsync(dni, ct)
                ?? await alumnos.GetByCrmCodigoAsync(codigo, ct);
            if (existente is not null)
            {
                filas.Add(Fila("Existente",
                    $"Ya existe: {existente.Nombres} {existente.Apellidos} (código {existente.CodigoAlumno}, DNI {existente.Dni ?? "—"})"));
                continue;
            }

            await alumnos.AddAsync(new Alumno
            {
                CodigoAlumno = codigo,
                Dni = dni,
                Nombres = Recortar(nombres, 120),
                Apellidos = Recortar(apellidos, 120),
                Carrera = carreraValor
            }, ct);
            filas.Add(Fila("Creado", null));
        }

        var creados = filas.Count(f => f.Estado == "Creado");
        var existentes = filas.Count(f => f.Estado == "Existente");
        var errores = filas.Count(f => f.Estado == "Error");

        await auditoria.AddAsync(new AuditoriaEvento
        {
            Usuario = user.UserName,
            Accion = "CARGA_ALUMNOS",
            Entidad = nameof(Alumno),
            ValorNuevo = JsonSerializer.Serialize(new { fileName, total = filas.Count, creados, existentes, errores })
        }, ct);
        await uow.SaveChangesAsync(ct);

        return new(fileName, filas.Count, creados, existentes, errores, Mensaje(creados, existentes, errores), filas);
    }

    public static byte[] GenerarPlantilla()
    {
        using var wb = new XLWorkbook();
        var ws = wb.AddWorksheet("Alumnos");
        var headers = new[] { "Dni", "CodigoAlumno", "NombreCompleto", "Carrera" };
        for (var i = 0; i < headers.Length; i++)
        {
            var cell = ws.Cell(1, i + 1);
            cell.Value = headers[i];
            cell.Style.Font.Bold = true;
            cell.Style.Font.FontColor = XLColor.White;
            cell.Style.Fill.BackgroundColor = XLColor.FromHtml("#003B70");
        }
        ws.Cell(2, 1).SetValue("70358963");
        ws.Cell(2, 2).SetValue("357095");
        ws.Cell(2, 3).Value = "EVELYN LILIANA CARHUAZ";
        ws.Cell(2, 4).Value = "Adm. y Gest. Logistica";
        ws.SheetView.FreezeRows(1);
        ws.Columns().AdjustToContents();

        var info = wb.AddWorksheet("Instrucciones");
        info.Cell(1, 1).Value = "Campo";
        info.Cell(1, 2).Value = "Obligatorio";
        info.Cell(1, 3).Value = "Detalle";
        info.Row(1).Style.Font.Bold = true;
        (string, string, string)[] rows =
        [
            ("Dni", "Sí", "Documento de identidad (8 dígitos)."),
            ("CodigoAlumno", "Sí", "Código académico del alumno. Si queda vacío se usa el DNI."),
            ("NombreCompleto", "Sí", "Nombres seguidos del apellido. La última palabra se guarda como apellido."),
            ("Carrera", "No", "Texto.")
        ];
        for (var i = 0; i < rows.Length; i++)
        {
            info.Cell(i + 2, 1).Value = rows[i].Item1;
            info.Cell(i + 2, 2).Value = rows[i].Item2;
            info.Cell(i + 2, 3).Value = rows[i].Item3;
        }
        info.Columns().AdjustToContents();

        using var ms = new MemoryStream();
        wb.SaveAs(ms);
        return ms.ToArray();
    }

    private static string Mensaje(int creados, int existentes, int errores)
    {
        var partes = new List<string> { $"{creados} alumno(s) registrado(s)" };
        if (existentes > 0) partes.Add($"{existentes} ya existían y no se modificaron");
        if (errores > 0) partes.Add($"{errores} con errores");
        return string.Join(", ", partes) + ".";
    }

    /// <summary>Excel guarda el DNI como número y pierde los ceros a la izquierda: se completa a 8 dígitos.</summary>
    private static string NormalizarDni(string dni) =>
        dni.Length is > 0 and < 8 && dni.All(char.IsDigit) ? dni.PadLeft(8, '0') : dni;

    /// <summary>Formato del Excel: nombres y primer apellido. La última palabra es el apellido.</summary>
    private static (string? Nombres, string Apellidos) SepararNombre(string nombreCompleto)
    {
        var partes = nombreCompleto.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (partes.Length < 2) return (null, "");
        return (string.Join(' ', partes[..^1]), partes[^1]);
    }

    private static string Recortar(string value, int max) => value.Length <= max ? value : value[..max];

    private static string Cell(IXLRow row, List<string> headers, string name)
    {
        var idx = headers.IndexOf(name);
        return idx < 0 ? "" : row.Cell(idx + 1).GetString().Trim();
    }
}
