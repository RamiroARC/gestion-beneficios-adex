import { Component, inject, signal } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MatCardModule } from '@angular/material/card';
import { MatIconModule } from '@angular/material/icon';
import { MatTableModule } from '@angular/material/table';
import { ApiService } from '../../core/api.service';
import { CargaDetalle, CargaMasiva } from '../../core/models';
import { apiErrorMessage } from '../../core/http-error';
import { NotifyService } from '../../core/notify.service';
import { EmptyStateComponent } from '../../shared/empty-state.component';
import { StatusChipComponent } from '../../shared/status-chip.component';

/** Sección 1: carga masiva de registros a migrar (contrataciones por empresa y alumno). */
@Component({
  selector: 'app-cargas-migracion',
  standalone: true,
  imports: [MatButtonModule, MatTableModule, MatCardModule, MatIconModule, StatusChipComponent, EmptyStateComponent],
  template: `
    <section class="carga-section">
      <p class="page__intro">
        Migración de contrataciones: cada fila vincula una empresa (RUC) con un alumno y su periodo. Fechas: yyyy-MM-dd.
        El RUC debe existir en Empresas; el DNI se crea en Alumnos si no existe.
      </p>
      <mat-card appearance="outlined">
        <mat-card-content>
          <div class="file-row">
            <input #fileInput type="file" accept=".xlsx" hidden (change)="onFile($event)" />
            <button mat-flat-button type="button" (click)="fileInput.click()">
              <mat-icon>upload_file</mat-icon>
              Seleccionar Excel
            </button>
            <button mat-stroked-button type="button" (click)="downloadPlantilla()" [disabled]="downloading()">
              <mat-icon>download</mat-icon>
              Descargar plantilla
            </button>
          </div>
        </mat-card-content>
      </mat-card>

      @if (carga(); as c) {
        <mat-card appearance="outlined">
          <mat-card-content>
            <p>
              Carga #{{ c.cargaId }} ·
              <app-status-chip [status]="c.estado" />
              · válidas {{ c.filasValidas }} / inválidas {{ c.filasInvalidas }}
              @if (c.filasProcesadas > 0) {
                · procesadas {{ c.filasProcesadas }} (registradas en Contrataciones)
              }
            </p>
            <button mat-flat-button type="button" (click)="confirmar()" [disabled]="c.filasValidas === 0 || c.estado !== 'Previsualizacion'">
              Confirmar válidos
            </button>
          </mat-card-content>
        </mat-card>
        <mat-card appearance="outlined" class="table-card">
          @if (detalles().length === 0) {
            <app-empty-state message="Sin filas en la previsualización." />
          } @else {
            <div class="table-wrap">
              <table mat-table [dataSource]="detalles()">
                <ng-container matColumnDef="fila"><th mat-header-cell *matHeaderCellDef>Fila</th><td mat-cell *matCellDef="let d">{{ d.numeroFila }}</td></ng-container>
                <ng-container matColumnDef="ruc"><th mat-header-cell *matHeaderCellDef>RUC</th><td mat-cell *matCellDef="let d">{{ d.ruc }}</td></ng-container>
                <ng-container matColumnDef="dni"><th mat-header-cell *matHeaderCellDef>DNI</th><td mat-cell *matCellDef="let d">{{ d.codigoAlumno }}</td></ng-container>
                <ng-container matColumnDef="alumno"><th mat-header-cell *matHeaderCellDef>Alumno</th><td mat-cell *matCellDef="let d">{{ d.nombres }} {{ d.apellidos }}</td></ng-container>
                <ng-container matColumnDef="fechas"><th mat-header-cell *matHeaderCellDef>Periodo</th><td mat-cell *matCellDef="let d">{{ d.fechaInicio }} → {{ d.fechaFin }}</td></ng-container>
                <ng-container matColumnDef="sueldo"><th mat-header-cell *matHeaderCellDef>Sueldo</th><td mat-cell *matCellDef="let d">{{ d.sueldo }}</td></ng-container>
                <ng-container matColumnDef="anio"><th mat-header-cell *matHeaderCellDef>Año</th><td mat-cell *matCellDef="let d">{{ d.anio }}</td></ng-container>
                <ng-container matColumnDef="ok">
                  <th mat-header-cell *matHeaderCellDef>Válido</th>
                  <td mat-cell *matCellDef="let d"><app-status-chip [status]="d.esValido ? 'Válido' : 'Inválido'" /></td>
                </ng-container>
                <ng-container matColumnDef="errores"><th mat-header-cell *matHeaderCellDef>Errores</th><td mat-cell *matCellDef="let d">{{ d.errores }}</td></ng-container>
                <tr mat-header-row *matHeaderRowDef="cols"></tr>
                <tr mat-row *matRowDef="let row; columns: cols"></tr>
              </table>
            </div>
          }
        </mat-card>
      }
    </section>
  `,
  styles: `
    .carga-section {
      display: flex;
      flex-direction: column;
      gap: 16px;
      padding-top: 16px;
    }
  `
})
export class CargasMigracionComponent {
  private readonly api = inject(ApiService);
  private readonly notify = inject(NotifyService);

  carga = signal<CargaMasiva | null>(null);
  detalles = signal<CargaDetalle[]>([]);
  downloading = signal(false);
  cols = ['fila', 'ruc', 'dni', 'alumno', 'fechas', 'sueldo', 'anio', 'ok', 'errores'];

  downloadPlantilla(): void {
    if (this.downloading()) return;
    this.downloading.set(true);
    this.api.downloadPlantillaCarga().subscribe({
      next: (blob) => {
        saveBlob(blob, 'plantilla-carga-masiva.xlsx');
        this.downloading.set(false);
        this.notify.success('Plantilla descargada.');
      },
      error: (e) => {
        this.downloading.set(false);
        this.notify.error(apiErrorMessage(e, 'No se pudo descargar la plantilla.'));
      }
    });
  }

  onFile(ev: Event): void {
    const input = ev.target as HTMLInputElement;
    const file = input.files?.[0];
    if (!file) return;
    this.api.uploadCarga(file).subscribe({
      next: (c) => {
        this.carga.set(c);
        this.notify.success('Archivo validado. Revise la previsualización.');
        this.loadDetalles(c.cargaId);
      },
      error: (e) => this.notify.error(apiErrorMessage(e, 'Error al subir'))
    });
    input.value = '';
  }

  confirmar(): void {
    const current = this.carga();
    if (!current) return;
    this.api.confirmarCarga(current.cargaId).subscribe({
      next: (c) => {
        this.carga.set(c);
        this.loadDetalles(c.cargaId);
        this.notify.success(`${c.filasProcesadas} contratación(es) registrada(s) correctamente.`);
      },
      error: (e) => this.notify.error(apiErrorMessage(e, 'Error al confirmar'))
    });
  }

  private loadDetalles(cargaId: number): void {
    this.api.cargaDetalles(cargaId).subscribe({
      next: (d) => this.detalles.set(d),
      error: (e) => this.notify.error(apiErrorMessage(e, 'No se pudo cargar la previsualización.'))
    });
  }
}

function saveBlob(blob: Blob, fileName: string): void {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = fileName;
  a.click();
  URL.revokeObjectURL(url);
}
