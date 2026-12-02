// Persistence contract implemented by the JSON time-series adapter.

abstract interface class TimeSeriesRepository {
  Future<Map<String, dynamic>?> load();
  Future<void> save(Map<String, dynamic> data);
}
