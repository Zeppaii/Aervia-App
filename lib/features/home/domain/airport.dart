class Airport {
  const Airport(this.code, this.city, this.name);
  final String code;
  final String city;
  final String name;
}

abstract interface class AirportRepository {
  Future<List<Airport>> list();
}
