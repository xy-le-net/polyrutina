// Settings and operational state contract consumed across feature layers.

import 'package:polyrutina/features/settings/domain/time_series.dart';

abstract interface class OperationalAccess {
  String get deviceId;
  int get firstRunUnixSec;
  Map<String, TimeSeries> get series;

  int nextMediaIndex();
  int nextExportIndex(String objectKey);

  Future<void> applySeriesMonth(
    String kind,
    int fieldId,
    int year,
    int month,
    Map<int, int> days, {
    int? at,
  });

  void setLastExportId(int id);
  void setLastRereadId(int id);
}
