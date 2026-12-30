import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/wisata_order.dart';

Future<Uint8List> buildTicketPdf(WisataOrder order) async {
  final document = pw.Document();
  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      build: (context) => pw.Container(
        padding: const pw.EdgeInsets.all(24),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.green800, width: 2),
          borderRadius: pw.BorderRadius.circular(16),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'LOCAVENTURE',
              style: pw.TextStyle(
                color: PdfColors.green800,
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 18),
            pw.Text(
              'E-TIKET WISATA',
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Text('Nomor pesanan: ${order.id}'),
            pw.Divider(color: PdfColors.green800),
            pw.SizedBox(height: 8),
            _ticketLine('Destinasi', order.namaWisata),
            _ticketLine('Lokasi', order.lokasi),
            _ticketLine(
              'Tanggal kunjungan',
              _formatDate(order.tanggalKunjungan),
            ),
            _ticketLine('Jumlah tiket', '${order.jumlahTiket} orang'),
            _ticketLine('Nama pemesan', order.namaPemesan),
            _ticketLine('Nomor telepon', order.nomorTelepon),
            _ticketLine('Alamat', order.alamatPemesan),
            _ticketLine(
              'Harga per tiket',
              order.hargaTiket ?? 'Tidak tersedia',
            ),
            pw.SizedBox(height: 16),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              color: PdfColors.green100,
              child: pw.Text(
                'STATUS PEMBAYARAN: LUNAS',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  color: PdfColors.green900,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Spacer(),
            pw.Text(
              'Tunjukkan e-tiket ini kepada petugas saat berkunjung.',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
      ),
    ),
  );
  return document.save();
}

pw.Widget _ticketLine(String label, String value) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 5),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(
        width: 110,
        child: pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
      ),
      pw.Expanded(
        child: pw.Text(
          value,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
      ),
    ],
  ),
);

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
