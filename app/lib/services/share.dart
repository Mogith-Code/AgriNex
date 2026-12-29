import 'dart:typed_data';
import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'account.dart';
import 'models.dart';

/// The rows of a receipt, the same on the screen, in the text and in the file.
List<(String, String)> receiptRows(Payment p) => [
      ('Receipt number', p.receipt),
      ('Payment date', fullDate(p.at)),
      ('Paid by', p.method),
      ('PayHere reference', p.ref),
      ('Plan period', p.period),
      ('Tax', 'LKR 0'),
    ];

String receiptText(Payment p) => 'AgriNex receipt\n${p.plan} · ${p.yearly ? 'Yearly' : 'Monthly'}\n${[for (final (k, v) in receiptRows(p)) '$k: $v'].join('\n')}\nTotal: ${money(p.amount)}${p.ref == 'DEMO' ? '\nDemo payment, no money was taken.' : ''}';

/// The receipt as a one-page PDF.
Future<Uint8List> receiptPdf(Payment p) {
  // The built-in PDF font has only basic characters.
  String plain(String s) => s.replaceAll('–', '-').replaceAll('·', '-').replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
  final green = PdfColor.fromInt(C.forest.toARGB32());
  final doc = pw.Document(title: 'AgriNex receipt ${p.receipt}');
  pw.Widget row(String k, String v, {bool bold = false}) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 10),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300))),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [pw.Text(k), pw.Text(plain(v), style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : null))]));
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a5,
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Text('AgriNex', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: green)),
      pw.SizedBox(height: 4),
      pw.Text('Receipt - ${plain(p.plan)}, ${p.yearly ? 'yearly' : 'monthly'} plan'),
      pw.SizedBox(height: 20),
      for (final (k, v) in receiptRows(p)) row(k, v),
      row('Total', money(p.amount), bold: true),
      if (p.ref == 'DEMO') pw.Padding(padding: const pw.EdgeInsets.only(top: 16), child: pw.Text('Demo payment. No money was taken.')),
    ]),
  ));
  return doc.save();
}

/// Opens the phone's share menu. The farmer can also save the file there.
Future<void> shareReceiptFile(Payment p) async => SharePlus.instance.share(ShareParams(files: [XFile.fromData(await receiptPdf(p), mimeType: 'application/pdf', name: 'agrinex-${p.receipt}.pdf')], fileNameOverrides: ['agrinex-${p.receipt}.pdf']));
Future<void> shareText(String text) => SharePlus.instance.share(ShareParams(text: text));
