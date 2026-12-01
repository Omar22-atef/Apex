import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/guest_pass_model.dart';

class GuestPassPdfService {
  static Future<Uint8List> generate(GuestPassRecord record) async {
    final document = pw.Document();

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        maxPages: 20,
        build: (context) => [
          pw.Center(
            child: pw.Text(
              'SMART CLUB',
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.black,
              ),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Center(
            child: pw.Text(
              'GUEST INVITATION',
              style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
            ),
          ),
          pw.SizedBox(height: 24),

          pw.Center(
            child: record.isUsable
                ? pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(
                      errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high,
                    ),
                    data: record.qrToken,
                    width: 190,
                    height: 190,
                    drawText: false,
                    backgroundColor: PdfColors.white,
                  )
                : pw.Text(
                    record.isExpired
                        ? 'INVITATION EXPIRED'
                        : 'INVITATION INACTIVE',
                    style: pw.TextStyle(
                      color: PdfColors.red,
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
          ),

          pw.SizedBox(height: 12),
          pw.Center(
            child: pw.Text(
              'Scan this QR code at the club entrance.',
              style: const pw.TextStyle(fontSize: 10),
            ),
          ),

          pw.SizedBox(height: 24),

          _detail('Guest Name', record.guestName),
          _detail('Invitation Code', record.passCode),
          _detail('Visit Date', record.visitDate),
          _detail('Created At', _formatDateTime(record.createdAt)),
          _detail('Expires At', _formatDateTime(record.expiresAt)),

          pw.SizedBox(height: 18),
          pw.Divider(color: PdfColors.grey300),
          pw.SizedBox(height: 10),

          pw.Text(
            'AUTHORIZED ACCESS',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),

          pw.SizedBox(height: 10),

          if (record.clearedZones.isEmpty)
            pw.Text('No access areas selected.')
          else
            ...record.clearedZones.map(
              (zone) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 7),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('•  '),
                    pw.Expanded(
                      child: pw.Text(
                        zone,
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          pw.SizedBox(height: 24),
          pw.Divider(color: PdfColors.grey300),
          pw.SizedBox(height: 10),

          pw.Center(
            child: pw.Text(
              'Reusable QR invitation. Valid for 24 hours '
              'from creation time.',
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
          ),
        ],
      ),
    );

    return document.save();
  }

  static pw.Widget _detail(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 115,
            child: pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDateTime(DateTime value) {
    final date = value.toLocal();

    String twoDigits(int number) => number.toString().padLeft(2, '0');

    return '${date.year}-'
        '${twoDigits(date.month)}-'
        '${twoDigits(date.day)} '
        '${twoDigits(date.hour)}:'
        '${twoDigits(date.minute)}';
  }
}
