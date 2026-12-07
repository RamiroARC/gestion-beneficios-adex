using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GestionBeneficios.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AgregarClavesForaneas : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_Canje_Beneficio_BeneficioId",
                table: "Canje");

            migrationBuilder.DropForeignKey(
                name: "FK_Canje_EmpresaAsociada_EmpresaId",
                table: "Canje");

            migrationBuilder.DropForeignKey(
                name: "FK_Contratacion_Alumno_AlumnoId",
                table: "Contratacion");

            migrationBuilder.DropForeignKey(
                name: "FK_Contratacion_EmpresaAsociada_EmpresaId",
                table: "Contratacion");

            migrationBuilder.DropForeignKey(
                name: "FK_PuntoMovimiento_EmpresaAsociada_EmpresaAsociadaEmpresaId",
                table: "PuntoMovimiento");

            migrationBuilder.DropIndex(
                name: "IX_PuntoMovimiento_EmpresaAsociadaEmpresaId",
                table: "PuntoMovimiento");

            migrationBuilder.DropColumn(
                name: "EmpresaAsociadaEmpresaId",
                table: "PuntoMovimiento");

            migrationBuilder.CreateIndex(
                name: "IX_PuntoMovimiento_CanjeId",
                table: "PuntoMovimiento",
                column: "CanjeId");

            migrationBuilder.CreateIndex(
                name: "IX_PuntoMovimiento_LoteId",
                table: "PuntoMovimiento",
                column: "LoteId");

            migrationBuilder.CreateIndex(
                name: "IX_PuntoLote_ContratacionId",
                table: "PuntoLote",
                column: "ContratacionId");

            migrationBuilder.CreateIndex(
                name: "IX_CorreoEnviado_PlantillaId",
                table: "CorreoEnviado",
                column: "PlantillaId");

            migrationBuilder.AddForeignKey(
                name: "FK_Canje_Beneficio_BeneficioId",
                table: "Canje",
                column: "BeneficioId",
                principalTable: "Beneficio",
                principalColumn: "BeneficioId");

            migrationBuilder.AddForeignKey(
                name: "FK_Canje_EmpresaAsociada_EmpresaId",
                table: "Canje",
                column: "EmpresaId",
                principalTable: "EmpresaAsociada",
                principalColumn: "EmpresaId");

            migrationBuilder.AddForeignKey(
                name: "FK_Contratacion_Alumno_AlumnoId",
                table: "Contratacion",
                column: "AlumnoId",
                principalTable: "Alumno",
                principalColumn: "AlumnoId");

            migrationBuilder.AddForeignKey(
                name: "FK_Contratacion_EmpresaAsociada_EmpresaId",
                table: "Contratacion",
                column: "EmpresaId",
                principalTable: "EmpresaAsociada",
                principalColumn: "EmpresaId");

            migrationBuilder.AddForeignKey(
                name: "FK_CorreoEnviado_PlantillaCorreo_PlantillaId",
                table: "CorreoEnviado",
                column: "PlantillaId",
                principalTable: "PlantillaCorreo",
                principalColumn: "PlantillaId");

            migrationBuilder.AddForeignKey(
                name: "FK_PuntoLote_Contratacion_ContratacionId",
                table: "PuntoLote",
                column: "ContratacionId",
                principalTable: "Contratacion",
                principalColumn: "ContratacionId");

            migrationBuilder.AddForeignKey(
                name: "FK_PuntoLote_EmpresaAsociada_EmpresaId",
                table: "PuntoLote",
                column: "EmpresaId",
                principalTable: "EmpresaAsociada",
                principalColumn: "EmpresaId");

            migrationBuilder.AddForeignKey(
                name: "FK_PuntoMovimiento_Canje_CanjeId",
                table: "PuntoMovimiento",
                column: "CanjeId",
                principalTable: "Canje",
                principalColumn: "CanjeId");

            migrationBuilder.AddForeignKey(
                name: "FK_PuntoMovimiento_EmpresaAsociada_EmpresaId",
                table: "PuntoMovimiento",
                column: "EmpresaId",
                principalTable: "EmpresaAsociada",
                principalColumn: "EmpresaId");

            migrationBuilder.AddForeignKey(
                name: "FK_PuntoMovimiento_PuntoLote_LoteId",
                table: "PuntoMovimiento",
                column: "LoteId",
                principalTable: "PuntoLote",
                principalColumn: "LoteId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_Canje_Beneficio_BeneficioId",
                table: "Canje");

            migrationBuilder.DropForeignKey(
                name: "FK_Canje_EmpresaAsociada_EmpresaId",
                table: "Canje");

            migrationBuilder.DropForeignKey(
                name: "FK_Contratacion_Alumno_AlumnoId",
                table: "Contratacion");

            migrationBuilder.DropForeignKey(
                name: "FK_Contratacion_EmpresaAsociada_EmpresaId",
                table: "Contratacion");

            migrationBuilder.DropForeignKey(
                name: "FK_CorreoEnviado_PlantillaCorreo_PlantillaId",
                table: "CorreoEnviado");

            migrationBuilder.DropForeignKey(
                name: "FK_PuntoLote_Contratacion_ContratacionId",
                table: "PuntoLote");

            migrationBuilder.DropForeignKey(
                name: "FK_PuntoLote_EmpresaAsociada_EmpresaId",
                table: "PuntoLote");

            migrationBuilder.DropForeignKey(
                name: "FK_PuntoMovimiento_Canje_CanjeId",
                table: "PuntoMovimiento");

            migrationBuilder.DropForeignKey(
                name: "FK_PuntoMovimiento_EmpresaAsociada_EmpresaId",
                table: "PuntoMovimiento");

            migrationBuilder.DropForeignKey(
                name: "FK_PuntoMovimiento_PuntoLote_LoteId",
                table: "PuntoMovimiento");

            migrationBuilder.DropIndex(
                name: "IX_PuntoMovimiento_CanjeId",
                table: "PuntoMovimiento");

            migrationBuilder.DropIndex(
                name: "IX_PuntoMovimiento_LoteId",
                table: "PuntoMovimiento");

            migrationBuilder.DropIndex(
                name: "IX_PuntoLote_ContratacionId",
                table: "PuntoLote");

            migrationBuilder.DropIndex(
                name: "IX_CorreoEnviado_PlantillaId",
                table: "CorreoEnviado");

            migrationBuilder.AddColumn<int>(
                name: "EmpresaAsociadaEmpresaId",
                table: "PuntoMovimiento",
                type: "int",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_PuntoMovimiento_EmpresaAsociadaEmpresaId",
                table: "PuntoMovimiento",
                column: "EmpresaAsociadaEmpresaId");

            migrationBuilder.AddForeignKey(
                name: "FK_Canje_Beneficio_BeneficioId",
                table: "Canje",
                column: "BeneficioId",
                principalTable: "Beneficio",
                principalColumn: "BeneficioId",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_Canje_EmpresaAsociada_EmpresaId",
                table: "Canje",
                column: "EmpresaId",
                principalTable: "EmpresaAsociada",
                principalColumn: "EmpresaId",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_Contratacion_Alumno_AlumnoId",
                table: "Contratacion",
                column: "AlumnoId",
                principalTable: "Alumno",
                principalColumn: "AlumnoId",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_Contratacion_EmpresaAsociada_EmpresaId",
                table: "Contratacion",
                column: "EmpresaId",
                principalTable: "EmpresaAsociada",
                principalColumn: "EmpresaId",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_PuntoMovimiento_EmpresaAsociada_EmpresaAsociadaEmpresaId",
                table: "PuntoMovimiento",
                column: "EmpresaAsociadaEmpresaId",
                principalTable: "EmpresaAsociada",
                principalColumn: "EmpresaId");
        }
    }
}
