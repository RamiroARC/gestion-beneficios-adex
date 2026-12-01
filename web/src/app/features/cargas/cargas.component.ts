import { Component } from '@angular/core';
import { MatCardModule } from '@angular/material/card';
import { MatTabsModule } from '@angular/material/tabs';
import { PageHeaderComponent } from '../../shared/page-header.component';
import { CargasAlumnosComponent } from './cargas-alumnos.component';
import { CargasMigracionComponent } from './cargas-migracion.component';

@Component({
  selector: 'app-cargas',
  standalone: true,
  imports: [MatCardModule, MatTabsModule, PageHeaderComponent, CargasMigracionComponent, CargasAlumnosComponent],
  template: `
    <section class="page">
      <app-page-header
        title="Carga masiva"
        subtitle="Elija la sección según lo que va a cargar. Los archivos deben ser .xlsx."
      />
      <mat-card appearance="outlined">
        <mat-tab-group animationDuration="0">
          <mat-tab label="Migración de registros">
            <app-cargas-migracion />
          </mat-tab>
          <mat-tab label="Carga de alumnos">
            <app-cargas-alumnos />
          </mat-tab>
        </mat-tab-group>
      </mat-card>
    </section>
  `
})
export class CargasComponent {}
