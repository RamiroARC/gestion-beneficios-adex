import { Component, computed, inject, signal } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MatCardModule } from '@angular/material/card';
import { MatIconModule } from '@angular/material/icon';
import { MatTableModule } from '@angular/material/table';
import { ApiService } from '../../core/api.service';
import { AlumnoCargaResultado } from '../../core/models';
import { apiErrorMessage } from '../../core/http-error';
import { NotifyService } from '../../core/notify.service';
import { StatusChipComponent } from '../../shared/status-chip.component';

/** Sección 2: carga masiva exclusiva de alumnos. Los que ya existen se informan y no se modifican. */
@Component({
  selector: 'app-cargas-alumnos',
  standalone: true,
  imports: [MatButtonModule, MatTableModule, MatCardModule, MatIconModule, StatusChipComponent],
  template: `
    <section class="carga-section">
      <p class="page__intro">
        Registra únicamente alumnos. Columnas: Dni, CodigoAlumno, NombreCompleto, Carrera.
        Si el alumno ya existe (por código o DNI) no se modifica y se informa en el resultado.
      </p>
      <mat-card appearance="outlined">
        <mat-card-content>
          <div class="file-row">
            <input #fileInput type="file" accept=".xlsx" hidden (change)="onFile($event)" />
            <button mat-flat-button type="button" (click)="fileInput.click()" [disabled]="uploading()">
              <mat-icon>upload_file</mat-icon>
              {{ uploading() ? 'Cargando…' : 'Seleccionar Excel de alumnos' }}
            </button>
            <button mat-stroked-button type="button" (click)="downloadPlantilla()" [disabled]="downloading()">
              <mat-icon>download</mat-icon>
              Descargar plantilla
            </button>
          </div>
        </mat-card-content>
      </mat-card>

      @if (resultado(); as r) {
        <mat-card appearance="outlined">
          <mat-card-content>
            <p class="resumen">
              <strong>{{ r.nombreArchivo }}</strong> · {{ r.total }} fila(s) ·
              <app-status-chip status="Creado" /> {{ r.creados }} ·
              <app-status-chip status="Existente" /> {{ r.existentes }} ·
              <app-status-chip status="Error" /> {{ r.errores }}
            </p>
            <p>{{ r.mensaje }}</p>
            @if (r.existentes > 0) {
              <div class="aviso" role="alert">
                <mat-icon>info</mat-icon>
                <div>
                  <strong>{{ r.existentes }} registro(s) ya existen en el sistema y no se cargaron:</strong>
                  <ul>
                    @for (f of existentes(); track f.fila) {
                      <li>Fila {{ f.fila }} · DNI {{ f.dni }} · {{ f.nombreCompleto }} — {{ f.mensaje }}</li>
                    }
                  </ul>
                </div>
              </div>
            }
          </mat-card-content>
        </mat-card>

        <mat-card appearance="outlined" class="table-card">
          <div class="table-wrap">
            <table mat-table [dataSource]="r.filas">
              <ng-container matColumnDef="fila"><th mat-header-cell *matHeaderCellDef>Fila</th><td mat-cell *matCellDef="let f">{{ f.fila }}</td></ng-container>
              <ng-container matColumnDef="dni"><th mat-header-cell *matHeaderCellDef>DNI</th><td mat-cell *matCellDef="let f">{{ f.dni }}</td></ng-container>
              <ng-container matColumnDef="codigo"><th mat-header-cell *matHeaderCellDef>Código</th><td mat-cell *matCellDef="let f">{{ f.codigoAlumno }}</td></ng-container>
              <ng-container matColumnDef="nombre"><th mat-header-cell *matHeaderCellDef>Nombre completo</th><td mat-cell *matCellDef="let f">{{ f.nombreCompleto }}</td></ng-container>
              <ng-container matColumnDef="carrera"><th mat-header-cell *matHeaderCellDef>Carrera</th><td mat-cell *matCellDef="let f">{{ f.carrera }}</td></ng-container>
              <ng-container matColumnDef="estado">
                <th mat-header-cell *matHeaderCellDef>Estado</th>
                <td mat-cell *matCellDef="let f"><app-status-chip [status]="f.estado" /></td>
              </ng-container>
              <ng-container matColumnDef="mensaje"><th mat-header-cell *matHeaderCellDef>Detalle</th><td mat-cell *matCellDef="let f">{{ f.mensaje }}</td></ng-container>
              <tr mat-header-row *matHeaderRowDef="cols"></tr>
              <tr mat-row *matRowDef="let row; columns: cols"></tr>
            </table>
          </div>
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
    .resumen {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 8px;
    }
    .aviso {
      display: flex;
      gap: 12px;
      padding: 12px 16px;
      border-radius: 8px;
      background: var(--adex-warning-container);
      color: var(--adex-warning);
    }
    .aviso ul {
      margin: 8px 0 0;
      padding-left: 20px;
      max-height: 220px;
      overflow-y: auto;
    }
  `
})
export class CargasAlumnosComponent {
  private readonly api = inject(ApiService);
  private readonly notify = inject(NotifyService);

  resultado = signal<AlumnoCargaResultado | null>(null);
  uploading = signal(false);
  downloading = signal(false);
  cols = ['fila', 'dni', 'codigo', 'nombre', 'carrera', 'estado', 'mensaje'];

  existentes = computed(() => this.resultado()?.filas.filter((f) => f.estado === 'Existente') ?? []);

  onFile(ev: Event): void {
    const input = ev.target as HTMLInputElement;
    const file = input.files?.[0];
    if (!file) return;
    this.uploading.set(true);
    this.api.uploadCargaAlumnos(file).subscribe({
      next: (r) => {
        this.uploading.set(false);
        this.resultado.set(r);
        if (r.existentes > 0 || r.errores > 0) this.notify.error(r.mensaje);
        else this.notify.success(r.mensaje);
      },
      error: (e) => {
        this.uploading.set(false);
        this.notify.error(apiErrorMessage(e, 'Error al cargar alumnos'));
      }
    });
    input.value = '';
  }

  downloadPlantilla(): void {
    if (this.downloading()) return;
    this.downloading.set(true);
    this.api.downloadPlantillaCargaAlumnos().subscribe({
      next: (blob) => {
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = 'plantilla-carga-alumnos.xlsx';
        a.click();
        URL.revokeObjectURL(url);
        this.downloading.set(false);
        this.notify.success('Plantilla descargada.');
      },
      error: (e) => {
        this.downloading.set(false);
        this.notify.error(apiErrorMessage(e, 'No se pudo descargar la plantilla.'));
      }
    });
  }
}
