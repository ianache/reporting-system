import { Pipe, PipeTransform } from '@angular/core';

/**
 * Formats a raw `SemanticResult` cell value for display.
 *
 * `SemanticResult.rows` carries raw values straight from the semantic layer
 * (`412.4`, `118`), matching what `reporting-service` returns. Units and
 * precision are presentation concerns, so they are applied here at render time
 * rather than being baked into the data by the data source.
 */
const FORMATTERS: Record<string, (value: unknown) => string> = {
  'distance.total': (value) => `${Number(value).toFixed(1)} km`,
  'speed.maximum': (value) => `${value} km/h`,
  'speed.average': (value) => `${value} km/h`,
};

@Pipe({
  name: 'columnValue',
  standalone: true,
})
export class ColumnValuePipe implements PipeTransform {
  transform(value: unknown, columnId: string): string {
    if (value === null || value === undefined) {
      return '';
    }
    const format = FORMATTERS[columnId];
    return format ? format(value) : String(value);
  }
}
