import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';

/// Invoices, sharing and handing off to other apps.
abstract final class Outside {
  static String _money(int v) {
    final s = v.toString();
    if (s.length <= 3) return s;
    final last = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '${parts.join(',')},$last';
  }

  static String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

  static String invoiceNumber(Gym g, Payment p) =>
      'INV-${g.code}-${p.at.year}-${p.id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase().padLeft(6, '0').substring(0, 6)}';

  /// A GST invoice for one payment. Membership fees include 18% GST, shown
  /// as CGST and SGST for a gym in the member's own state.
  static Future<File> invoice(Gym g, Person member, Payment p) async {
    final doc = pw.Document(title: 'Invoice ${invoiceNumber(g, p)}', author: g.name);
    final base = (p.amount / 1.18).round();
    final tax = p.amount - base;
    final half = tax ~/ 2;
    const green = PdfColor.fromInt(0xFF22601F);
    const grey = PdfColor.fromInt(0xFF6B7368);
    pw.Widget row(String a, String b, {bool bold = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(a, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : null)),
          ),
          pw.Text(b, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : null)),
        ],
      ),
    );
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        g.name,
                        style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: green),
                      ),
                      pw.Text(g.area, style: const pw.TextStyle(color: grey)),
                      if (g.gstin.isNotEmpty) pw.Text('GSTIN ${g.gstin}', style: const pw.TextStyle(color: grey)),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(g.gstin.isEmpty ? 'RECEIPT' : 'TAX INVOICE', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                    pw.Text(invoiceNumber(g, p)),
                    pw.Text('Date ${_date(p.at)}', style: const pw.TextStyle(color: grey)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 28),
            pw.Text('Billed to', style: const pw.TextStyle(color: grey)),
            pw.Text(member.name, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            if (member.phone.isNotEmpty) pw.Text('+91 ${member.phone}'),
            pw.SizedBox(height: 24),
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                children: [
                  row('Description', 'Amount (INR)', bold: true),
                  pw.Divider(color: PdfColors.grey300),
                  row(
                    'Gym membership, ${p.plan.isEmpty ? member.plan : p.plan}${p.from != null && p.until != null ? ' (${_date(p.from!)} to ${_date(p.until!)})' : ''}\nSAC 999723',
                    _money(g.gstin.isEmpty ? p.amount : base),
                  ),
                  if (g.gstin.isNotEmpty) ...[row('CGST 9%', _money(half)), row('SGST 9%', _money(tax - half))],
                  pw.Divider(color: PdfColors.grey300),
                  row('Total', 'Rs ${_money(p.amount)}', bold: true),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Text('Paid by ${p.method}${p.ref.isNotEmpty ? ', UPI ref ${p.ref}' : ''} on ${_date(p.at)}.'),
            pw.Spacer(),
            pw.Text('Thank you for training with ${g.name}.', style: const pw.TextStyle(color: grey)),
            pw.Text('Made with GymGen. This is a computer-generated document and needs no signature.', style: const pw.TextStyle(color: grey, fontSize: 9)),
          ],
        ),
      ),
    );
    final dir = Directory('${(await getTemporaryDirectory()).path}/invoices')..createSync(recursive: true);
    final f = File('${dir.path}/${invoiceNumber(g, p)}.pdf');
    await f.writeAsBytes(await doc.save());
    return f;
  }

  /// The phone's own share sheet: WhatsApp, Gmail, Drive, Bluetooth, anything.
  static Future<void> shareFile(File f, {required String text}) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(f.path, mimeType: f.path.endsWith('.pdf') ? 'application/pdf' : 'application/json')],
          text: text,
          subject: text,
        ),
      );
    } catch (_) {}
  }

  static Future<void> shareText(String text) async {
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {}
  }

  /// Opens a UPI app with the amount and the gym's UPI ID filled in.
  static Future<bool> upi(Gym g, int amount, String note) async {
    final uri = Uri(scheme: 'upi', host: 'pay', queryParameters: {'pa': g.upi, 'pn': g.name, 'am': '$amount.00', 'cu': 'INR', 'tn': note});
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Opens a WhatsApp chat with the message typed in, ready to send.
  static Future<bool> whatsapp(String phone, String text) async {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final uri = Uri.parse('https://wa.me/${digits.length == 10 ? '91$digits' : digits}?text=${Uri.encodeComponent(text)}');
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
