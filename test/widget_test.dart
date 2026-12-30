import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:locaventure/data/wisata_seed_data.dart';
import 'package:locaventure/data/ticket_pdf.dart';
import 'package:locaventure/main.dart';
import 'package:locaventure/models/wisata.dart';
import 'package:locaventure/models/wisata_order.dart';

void main() {
  test('dataset destinasi punya id unik dan kategori valid', () {
    expect(wisataSeed.map((item) => item.id).toSet().length, wisataSeed.length);
    expect(wisataSeed, hasLength(11));
    expect(wisataSeed, isNotEmpty);
    expect(
      wisataSeed.every((item) => kategoriWisata.contains(item.kategori)),
      isTrue,
    );
    expect(
      wisataSeed.every(
        (item) =>
            item.alamat != null &&
            item.hargaTiket != null &&
            item.jamBuka != null &&
            item.rating != null &&
            item.gambar != null,
      ),
      isTrue,
    );
    expect(
      wisataSeed.map((item) => item.id),
      containsAll([
        'kebun-raya-cibodas',
        'curug-cibeureum',
        'pantai-apra',
        'pantai-sereg',
        'waduk-cirata',
      ]),
    );
  });

  test('semua destinasi seed menunjuk ke file gambar yang tersedia', () {
    expect(
      wisataSeed.every(
        (item) => item.gambar != null && File(item.gambar!).existsSync(),
      ),
      isTrue,
    );
  });

  test('model wisata dapat dikonversi ke JSON dan kembali', () {
    const item = Wisata(
      id: 'uji',
      nama: 'Wisata Uji',
      kategori: 'Alam & Curug',
      lokasi: 'Cianjur',
      deskripsi: 'Deskripsi',
      gambar: 'assets/images/wisata-uji.jpg',
    );
    final restored = Wisata.fromJson(item.toJson());
    expect(restored.nama, item.nama);
    expect(restored.gambar, item.gambar);
    expect(item.copyWith(isPopular: true).isPopular, isTrue);
  });

  test('copyWith wisata dapat mengubah data destinasi', () {
    const item = Wisata(
      id: 'uji',
      nama: 'Wisata Lama',
      kategori: 'Pantai',
      lokasi: 'Cianjur',
      deskripsi: 'Deskripsi lama',
    );
    final edited = item.copyWith(
      nama: 'Wisata Baru',
      lokasi: 'Kabupaten Cianjur',
    );
    expect(edited.nama, 'Wisata Baru');
    expect(edited.lokasi, 'Kabupaten Cianjur');
    expect(edited.id, item.id);
  });

  test('pesanan wisata dapat disimpan dan dibaca kembali', () {
    final order = WisataOrder(
      id: 'order-uji',
      wisataId: 'curug-cikondang',
      namaWisata: 'Curug Cikondang',
      lokasi: 'Kabupaten Cianjur',
      tanggalKunjungan: DateTime(2026, 12, 31),
      jumlahTiket: 2,
      namaPemesan: 'Wisatawan',
      status: 'Menunggu konfirmasi admin',
      hargaTiket: 'Rp 10.000',
      paymentInstructions: 'Instruksi transfer admin',
      paymentReference: 'TRX-123',
      nomorTelepon: '08123456789',
      nikPemesan: '3201234567890123',
      alamatPemesan: 'Alamat wisatawan',
      akunPemesan: 'akun-wisatawan',
    );
    final restored = WisataOrder.fromJson(order.toJson());
    expect(restored.id, order.id);
    expect(restored.tanggalKunjungan, order.tanggalKunjungan);
    expect(restored.jumlahTiket, 2);
    expect(restored.paymentInstructions, order.paymentInstructions);
    expect(restored.paymentReference, order.paymentReference);
    expect(restored.isPaid, isFalse);
    expect(restored.nomorTelepon, order.nomorTelepon);
    expect(restored.nikPemesan, order.nikPemesan);
    expect(restored.alamatPemesan, order.alamatPemesan);
    expect(restored.akunPemesan, order.akunPemesan);
    expect(
      WisataOrder.fromJson(order.copyWith(isPaid: true).toJson()).isPaid,
      isTrue,
    );
  });

  test('e-tiket PDF memuat dokumen PDF yang valid', () async {
    final bytes = await buildTicketPdf(
      WisataOrder(
        id: 'order-pdf',
        wisataId: 'curug-cikondang',
        namaWisata: 'Curug Cikondang',
        lokasi: 'Kabupaten Cianjur',
        tanggalKunjungan: DateTime(2026, 12, 31),
        jumlahTiket: 2,
        namaPemesan: 'Alya Putri',
        nomorTelepon: '081234567890',
        alamatPemesan: 'Jl. Cianjur No. 10',
        status: 'Tiket diterbitkan',
        isPaid: true,
      ),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  testWidgets('aplikasi menampilkan katalog dan navigasi utama', (
    tester,
  ) async {
    const channel = MethodChannel('com.locaventure.cianjur/local');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'read') return <String>[];
          if (call.method == 'readString') {
            if (call.arguments['key'] == 'role') return 'wisatawan';
            if (call.arguments['key'] == 'accountName') {
              return 'Pengguna Wisatawan';
            }
          }
          return null;
        });
    await tester.pumpWidget(const LocaventureApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Jelajahi Keindahan\nCianjur'), findsOneWidget);
    await tester.tap(find.text('Jelajah').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Jelajahi Cianjur'), findsOneWidget);
    expect(find.text('Curug Cikondang'), findsWidgets);
    await tester.tap(find.text('Favorit').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Belum ada favorit'), findsOneWidget);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('dashboard admin membuka menu kelola dan pesanan', (
    tester,
  ) async {
    const channel = MethodChannel('com.locaventure.cianjur/local');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'read') return <String>[];
          if (call.method == 'readString') {
            if (call.arguments['key'] == 'role') return 'admin';
            if (call.arguments['key'] == 'accountName') return 'Administrator';
          }
          return null;
        });

    await tester.pumpWidget(const LocaventureApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Kelola katalog destinasi'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Jelajahi Cianjur'), findsOneWidget);
    expect(find.text('Tambah'), findsOneWidget);

    await tester.tap(find.text('Pesanan').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Pesanan Wisatawan'), findsOneWidget);

    await tester.tap(find.text('Akun').last);
    await tester.pumpAndSettle();
    expect(find.text('Akun Locaventure'), findsOneWidget);
    for (var i = 0; i < 4 && find.text('Terang').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
    }
    expect(find.text('Terang'), findsOneWidget);
    expect(find.text('Gelap'), findsOneWidget);
    expect(find.text('Sistem'), findsNothing);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('wisatawan memilih tanggal dan jumlah tiket untuk memesan', (
    tester,
  ) async {
    const channel = MethodChannel('com.locaventure.cianjur/local');
    String? downloadedFilename;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'read') return <String>[];
          if (call.method == 'readString') {
            if (call.arguments['key'] == 'role') return 'wisatawan';
            if (call.arguments['key'] == 'accountName') {
              return 'Pengguna Wisatawan';
            }
          }
          if (call.method == 'saveTicketPdf') {
            downloadedFilename =
                (call.arguments as Map<Object?, Object?>)['filename'] as String;
            return 'content://downloads/locaventure-ticket.pdf';
          }
          return null;
        });

    await tester.pumpWidget(const LocaventureApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Jelajah').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Curug Cikondang').first);
    await tester.pumpAndSettle();
    expect(find.text('Detail destinasi'), findsOneWidget);
    for (
      var i = 0;
      i < 5 && find.text('Pesan tiket sekarang').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
    }
    expect(find.text('Pesan tiket sekarang'), findsOneWidget);
    await tester.tap(find.text('Pesan tiket sekarang'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Alya Putri');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      '3201234567890123abc',
    );
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).at(1))
          .controller!
          .text,
      '3201234567890123',
    );
    await tester.enterText(find.byType(TextFormField).at(2), '081234567890abc');
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).at(2))
          .controller!
          .text,
      '081234567890',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).last,
      'Jl. Cianjur No. 10, Jawa Barat',
    );

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih tanggal kunjungan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tambah tiket'));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('Lanjutkan pemesanan'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi pemesanan'), findsOneWidget);
    await tester.tap(find.text('Konfirmasi pesanan'));
    await tester.pumpAndSettle();
    expect(
      find.text('Pesanan dikirim ke admin untuk dikonfirmasi.'),
      findsOneWidget,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesanan').last);
    await tester.pumpAndSettle();
    expect(find.text('Curug Cikondang'), findsOneWidget);
    expect(find.textContaining('2 tiket'), findsOneWidget);
    expect(find.text('Menunggu konfirmasi admin'), findsOneWidget);

    await tester.tap(find.text('Akun').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'admin');
    await tester.enterText(find.byType(TextFormField).at(1), 'admin123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesanan').last);
    await tester.pumpAndSettle();
    expect(find.text('Nama: Alya Putri'), findsOneWidget);
    expect(find.text('NIK: 3201234567890123'), findsOneWidget);
    expect(find.text('Telepon: 081234567890'), findsOneWidget);
    expect(find.text('Alamat: Jl. Cianjur No. 10, Jawa Barat'), findsOneWidget);
    await tester.tap(find.text('Setujui & kirim instruksi'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).last,
      'Transfer ke rekening resmi pengelola',
    );
    await tester.tap(find.text('Kirim instruksi'));
    await tester.pumpAndSettle();
    expect(find.text('Menunggu pembayaran'), findsOneWidget);
    expect(
      find.text('Instruksi admin: Transfer ke rekening resmi pengelola'),
      findsOneWidget,
    );

    await tester.tap(find.text('Akun').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'wisatawan');
    await tester.enterText(find.byType(TextFormField).at(1), 'user123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesanan').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim konfirmasi pembayaran'));
    await tester.pumpAndSettle();
    expect(find.text('Transfer ke rekening resmi pengelola'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).last,
      'TRX-PEMBAYARAN-001',
    );
    await tester.tap(find.text('Kirim ke admin'));
    await tester.pumpAndSettle();
    expect(find.text('Menunggu verifikasi pembayaran'), findsOneWidget);

    await tester.tap(find.text('Akun').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'admin');
    await tester.enterText(find.byType(TextFormField).at(1), 'admin123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesanan').last);
    await tester.pumpAndSettle();
    expect(
      find.text('Referensi pembayaran: TRX-PEMBAYARAN-001'),
      findsOneWidget,
    );
    expect(tester.widget<Checkbox>(find.byType(Checkbox).last).value, isFalse);
    await tester.tap(find.text('Verifikasi & terbitkan tiket').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verifikasi & terbitkan tiket').last);
    await tester.pumpAndSettle();
    expect(find.text('Tiket diterbitkan'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox).last).value, isTrue);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    expect(find.text('Belum lunas'), findsOneWidget);
    expect(find.text('Menunggu verifikasi pembayaran'), findsOneWidget);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    expect(find.text('Lunas'), findsOneWidget);
    expect(find.text('Tiket diterbitkan'), findsOneWidget);

    await tester.tap(find.text('Akun').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'wisatawan');
    await tester.enterText(find.byType(TextFormField).at(1), 'user123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesanan').last);
    await tester.pumpAndSettle();
    expect(find.text('Nama: Alya Putri'), findsOneWidget);
    await tester.tap(find.text('Unduh e-tiket PDF'));
    await tester.pumpAndSettle();
    expect(downloadedFilename, startsWith('e-tiket-order-'));
    expect(
      find.text('E-tiket tersimpan di folder Downloads/Locaventure.'),
      findsOneWidget,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
}
