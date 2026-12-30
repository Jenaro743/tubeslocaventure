class WisataOrder {
  const WisataOrder({
    required this.id,
    required this.wisataId,
    required this.namaWisata,
    required this.lokasi,
    required this.tanggalKunjungan,
    required this.jumlahTiket,
    required this.namaPemesan,
    required this.status,
    this.hargaTiket,
    this.paymentInstructions,
    this.paymentReference,
    this.isPaid = false,
    this.nomorTelepon = '',
    this.nikPemesan = '',
    this.alamatPemesan = '',
    this.akunPemesan,
  });

  final String id;
  final String wisataId;
  final String namaWisata;
  final String lokasi;
  final DateTime tanggalKunjungan;
  final int jumlahTiket;
  final String namaPemesan;
  final String status;
  final String? hargaTiket;
  final String? paymentInstructions;
  final String? paymentReference;
  final bool isPaid;
  final String nomorTelepon;
  final String nikPemesan;
  final String alamatPemesan;
  final String? akunPemesan;

  factory WisataOrder.fromJson(Map<String, dynamic> json) => WisataOrder(
    id: json['id'] as String,
    wisataId: json['wisataId'] as String,
    namaWisata: json['namaWisata'] as String,
    lokasi: json['lokasi'] as String,
    tanggalKunjungan: DateTime.parse(json['tanggalKunjungan'] as String),
    jumlahTiket: json['jumlahTiket'] as int,
    namaPemesan: json['namaPemesan'] as String,
    status: json['status'] as String,
    hargaTiket: json['hargaTiket'] as String?,
    paymentInstructions: json['paymentInstructions'] as String?,
    paymentReference: json['paymentReference'] as String?,
    isPaid: json['isPaid'] as bool? ?? false,
    nomorTelepon: json['nomorTelepon'] as String? ?? '',
    nikPemesan: json['nikPemesan'] as String? ?? '',
    alamatPemesan: json['alamatPemesan'] as String? ?? '',
    akunPemesan: json['akunPemesan'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'wisataId': wisataId,
    'namaWisata': namaWisata,
    'lokasi': lokasi,
    'tanggalKunjungan': tanggalKunjungan.toIso8601String(),
    'jumlahTiket': jumlahTiket,
    'namaPemesan': namaPemesan,
    'status': status,
    'hargaTiket': hargaTiket,
    'paymentInstructions': paymentInstructions,
    'paymentReference': paymentReference,
    'isPaid': isPaid,
    'nomorTelepon': nomorTelepon,
    'nikPemesan': nikPemesan,
    'alamatPemesan': alamatPemesan,
    'akunPemesan': akunPemesan,
  };

  WisataOrder copyWith({
    String? status,
    String? paymentInstructions,
    String? paymentReference,
    bool? isPaid,
    String? namaPemesan,
    String? nomorTelepon,
    String? nikPemesan,
    String? alamatPemesan,
    String? akunPemesan,
  }) => WisataOrder(
    id: id,
    wisataId: wisataId,
    namaWisata: namaWisata,
    lokasi: lokasi,
    tanggalKunjungan: tanggalKunjungan,
    jumlahTiket: jumlahTiket,
    namaPemesan: namaPemesan ?? this.namaPemesan,
    status: status ?? this.status,
    hargaTiket: hargaTiket,
    paymentInstructions: paymentInstructions ?? this.paymentInstructions,
    paymentReference: paymentReference ?? this.paymentReference,
    isPaid: isPaid ?? this.isPaid,
    nomorTelepon: nomorTelepon ?? this.nomorTelepon,
    nikPemesan: nikPemesan ?? this.nikPemesan,
    alamatPemesan: alamatPemesan ?? this.alamatPemesan,
    akunPemesan: akunPemesan ?? this.akunPemesan,
  );
}
