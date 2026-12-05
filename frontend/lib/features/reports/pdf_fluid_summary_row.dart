import 'package:frontend_dialysis_record/features/sessions/models/monthly_ultrafiltration_summary.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Construye la fila resumen de promedios diarios y balance UF/Retención para reportes PDF.
pw.Widget buildPdfFluidSummaryRow({
  required String changesSubtitle,
  required String changesAverageText,
  required String periodLabel,
  required String periodSubtitle,
  required WeeklyFluidSummaryItem periodItem,
  required List<WeeklyFluidSummaryItem> weeklyItems,
}) {
  pw.Widget box(
    String label,
    String subtitle,
    String value, {
    PdfColor? valueColor,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey800,
              ),
            ),
            if (subtitle.isNotEmpty) ...[
              pw.SizedBox(height: 1),
              pw.Text(
                subtitle,
                style: const pw.TextStyle(
                  fontSize: 5.5,
                  color: PdfColors.grey600,
                ),
              ),
            ],
            pw.SizedBox(height: 2),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: valueColor ?? PdfColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget fluidBox(String label, String subtitle, WeeklyFluidSummaryItem item) {
    final String displayVal;
    final PdfColor color;

    switch (item.status) {
      case WeeklyFluidStatus.ultrafiltration:
        displayVal = 'UF: ${item.formattedValue}';
        color = PdfColor.fromHex('#2E7D32');
        break;
      case WeeklyFluidStatus.retention:
        displayVal = 'Retención: ${item.formattedValue}';
        color = PdfColor.fromHex('#C0392B');
        break;
      case WeeklyFluidStatus.neutral:
        displayVal = 'Neutro: 0 ml/día';
        color = PdfColors.black;
        break;
      case WeeklyFluidStatus.noData:
        displayVal = '--';
        color = PdfColors.grey600;
        break;
    }

    return box(label, subtitle, displayVal, valueColor: color);
  }

  return pw.Row(
    children: [
      box('Cambios diarios', changesSubtitle, changesAverageText),
      fluidBox(periodLabel, periodSubtitle, periodItem),
      ...weeklyItems.map(
        (wItem) => fluidBox('Semana ${wItem.weekNumber}', wItem.dateRangeLabel, wItem),
      ),
    ],
  );
}
