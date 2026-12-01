# Carga masiva Excel

La pantalla **Carga masiva** (`/cargas`, roles Administrador y Operador) tiene dos secciones.

---

## 1. Migración de registros (contrataciones)

Flujo en dos pasos: subir y previsualizar, luego confirmar los válidos.

Primera fila (headers, minúsculas sin espacios):

| ruc | codigoalumno | nombres | apellidos | fechainicio | fechafin | sueldo | anio | mescontratacion |
|-----|--------------|---------|-----------|-------------|----------|--------|------|-----------------|
| 20600987654 | A100 | Luis | Gómez | 2026-01-15 | 2026-04-15 | 1300 | 2026 | 1 |

Notas:

- Fechas en formato `YYYY-MM-DD` o serial Excel.
- El RUC debe existir en CRM (mock o sync previo).
- Periodo de vigencia: **meses enteros**; fracciones se marcan inválidas.
- Endpoints: `GET /api/v1/cargas-masivas/plantilla`, `POST /api/v1/cargas-masivas`, `GET {id}/detalles`, `POST {id}/confirmar`, `GET {id}/errores`.

---

## 2. Carga de alumnos

Registra **únicamente alumnos**, en un solo paso (sin previsualización).

Primera fila (no distingue mayúsculas):

| Dni | CodigoAlumno | NombreCompleto | Carrera |
|-----|--------------|----------------|---------|
| 70358963 | 357095 | EVELYN LILIANA CARHUAZ | Adm. y Gest. Logistica |

Reglas:

- Obligatorias: `Dni`, `CodigoAlumno` (si la celda queda vacía se usa el DNI) y `NombreCompleto`. `Carrera` es opcional.
- `NombreCompleto` se separa así: la **última palabra** es el apellido y el resto son los nombres. Un nombre de una sola palabra se marca como error.
- Si el DNI tiene menos de 8 dígitos (Excel pierde los ceros iniciales) se completa con ceros a la izquierda.
- **Alumno existente:** se considera existente si coincide el código, el DNI o el código CRM. No se modifica y se informa en el resultado (estado `Existente`, con el nombre y código que ya figuran en el sistema).
- Filas repetidas dentro del mismo archivo se marcan `Error` (duplicado en el archivo).
- Cada carga queda registrada en Auditoría (`CARGA_ALUMNOS`).

Resultado por fila: `Creado`, `Existente` o `Error`, más un mensaje resumen
(por ejemplo: «0 alumno(s) registrado(s), 50 ya existían y no se modificaron.»).

Endpoints: `GET /api/v1/cargas-masivas/alumnos/plantilla` y `POST /api/v1/cargas-masivas/alumnos` (multipart, campo `file`, solo `.xlsx`).
