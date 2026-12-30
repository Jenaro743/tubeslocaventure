class Wisata {
  const Wisata({
    required this.id,
    required this.nama,
    required this.kategori,
    required this.lokasi,
    required this.deskripsi,
    this.alamat,
    this.hargaTiket,
    this.jamBuka,
    this.gambar,
    this.galeri = const [],
    this.rating,
    this.fasilitas = const [],
    this.latitude,
    this.longitude,
    this.kontak,
    this.isFeatured = false,
    this.isPopular = false,
  });

  final String id;
  final String nama;
  final String kategori;
  final String lokasi;
  final String? alamat;
  final String? hargaTiket;
  final String? jamBuka;
  final String deskripsi;
  final String? gambar;
  final List<String> galeri;
  final double? rating;
  final List<String> fasilitas;
  final double? latitude;
  final double? longitude;
  final String? kontak;
  final bool isFeatured;
  final bool isPopular;

  factory Wisata.fromJson(Map<String, dynamic> json) => Wisata(
    id: json['id'] as String,
    nama: json['nama'] as String,
    kategori: json['kategori'] as String,
    lokasi: json['lokasi'] as String,
    alamat: json['alamat'] as String?,
    hargaTiket: json['hargaTiket'] as String?,
    jamBuka: json['jamBuka'] as String?,
    deskripsi: json['deskripsi'] as String,
    gambar: json['gambar'] as String?,
    galeri: List<String>.from(json['galeri'] as List? ?? const []),
    rating: (json['rating'] as num?)?.toDouble(),
    fasilitas: List<String>.from(json['fasilitas'] as List? ?? const []),
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    kontak: json['kontak'] as String?,
    isFeatured: json['isFeatured'] as bool? ?? false,
    isPopular: json['isPopular'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nama': nama,
    'kategori': kategori,
    'lokasi': lokasi,
    'alamat': alamat,
    'hargaTiket': hargaTiket,
    'jamBuka': jamBuka,
    'deskripsi': deskripsi,
    'gambar': gambar,
    'galeri': galeri,
    'rating': rating,
    'fasilitas': fasilitas,
    'latitude': latitude,
    'longitude': longitude,
    'kontak': kontak,
    'isFeatured': isFeatured,
    'isPopular': isPopular,
  };

  Wisata copyWith({
    String? id,
    String? nama,
    String? kategori,
    String? lokasi,
    String? alamat,
    String? hargaTiket,
    String? jamBuka,
    String? deskripsi,
    String? gambar,
    List<String>? galeri,
    double? rating,
    List<String>? fasilitas,
    double? latitude,
    double? longitude,
    String? kontak,
    bool? isFeatured,
    bool? isPopular,
  }) => Wisata(
    id: id ?? this.id,
    nama: nama ?? this.nama,
    kategori: kategori ?? this.kategori,
    lokasi: lokasi ?? this.lokasi,
    alamat: alamat ?? this.alamat,
    hargaTiket: hargaTiket ?? this.hargaTiket,
    jamBuka: jamBuka ?? this.jamBuka,
    deskripsi: deskripsi ?? this.deskripsi,
    gambar: gambar ?? this.gambar,
    galeri: galeri ?? this.galeri,
    rating: rating ?? this.rating,
    fasilitas: fasilitas ?? this.fasilitas,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    kontak: kontak ?? this.kontak,
    isFeatured: isFeatured ?? this.isFeatured,
    isPopular: isPopular ?? this.isPopular,
  );
}
