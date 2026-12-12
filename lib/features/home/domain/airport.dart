class Airport {
  const Airport(this.code, this.city, this.name, [this.zone = 'Asia/Jakarta']);
  final String code;
  final String city;
  final String name;
  final String zone;

  static const domestic = {
    'CGK': Airport('CGK', 'Jakarta', 'Soekarno-Hatta'),
    'DPS': Airport('DPS', 'Denpasar', 'I Gusti Ngurah Rai', 'Asia/Makassar'),
    'SUB': Airport('SUB', 'Surabaya', 'Juanda'),
    'KNO': Airport('KNO', 'Medan', 'Kualanamu', 'Asia/Jakarta'),
    'YIA': Airport(
      'YIA',
      'Yogyakarta',
      'Yogyakarta International Airport',
      'Asia/Jakarta',
    ),
    'UPG': Airport('UPG', 'Makassar', 'Sultan Hasanuddin', 'Asia/Makassar'),
    'BPN': Airport(
      'BPN',
      'Balikpapan',
      'Sultan Aji Muhammad Sulaiman Sepinggan',
      'Asia/Makassar',
    ),
    'LOP': Airport('LOP', 'Lombok', 'Zainuddin Abdul Madjid', 'Asia/Makassar'),
  };
}

abstract interface class AirportRepository {
  Future<List<Airport>> list();
}
