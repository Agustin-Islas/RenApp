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
  // A4 landscape width (841.89) - margins (48) = 793.89 pt útiles.
  // Columna izquierda (Cambios diarios + UF del período/mensual) + máx. 4 semanas por fila = 5 columnas.
  const usableWidth = 793.0;
  const spacing = 4.0;
  const sectionGap = 12.0;
  const totalColumns = 5;
  final cardWidth =
      (usableWidth - sectionGap - spacing * (totalColumns - 2)) / totalColumns;

  pw.Widget box(
    String label,
    String subtitle,
    String value, {
    PdfColor? valueColor,
    bool highlighted = false,
  }) {
    final primary = PdfColor.fromInt(0xFF256D85);
    return pw.Container(
      width: cardWidth,
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        decoration: pw.BoxDecoration(
          color: highlighted ? PdfColor.fromInt(0xFFE7F3F7) : PdfColors.white,
          border: pw.Border.all(
            color: highlighted ? primary : PdfColors.grey400,
            width: highlighted ? 1.0 : 0.5,
          ),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: highlighted ? 8.0 : 7.5,
                fontWeight: pw.FontWeight.bold,
                color: highlighted ? primary : PdfColors.grey800,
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
                fontSize: highlighted ? 9.5 : 8.5,
                fontWeight: pw.FontWeight.bold,
                color: valueColor ?? PdfColors.black,
              ),
            ),
          ],
        ),
    );
  }

  pw.Widget fluidBox(
    String label,
    String subtitle,
    WeeklyFluidSummaryItem item, {
    bool highlighted = false,
  }) {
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

    return box(
      label,
      subtitle,
      displayVal,
      valueColor: color,
      highlighted: highlighted,
    );
  }

  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Column(
        children: [
          box('Cambios diarios', changesSubtitle, changesAverageText),
          pw.SizedBox(height: spacing),
          fluidBox(periodLabel, periodSubtitle, periodItem, highlighted: true),
        ],
      ),
      pw.SizedBox(width: sectionGap),
      pw.Expanded(
        child: pw.Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: weeklyItems
              .map(
                (wItem) => fluidBox(
                  'Semana ${wItem.weekNumber}',
                  wItem.dateRangeLabel,
                  wItem,
                ),
              )
              .toList(),
        ),
      ),
    ],
  );
}
