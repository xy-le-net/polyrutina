import 'package:polyrutina/core/data/installation_identity_store.dart';

class MemoryInstallationIdentityStore implements InstallationIdentityStore {
  String currentKey = '00000000-0000-4000-8000-000000000001';
  int _nextKey = 2;

  @override
  Future<String> getOrCreateOriginKey() async => currentKey;

  @override
  Future<String> replaceOriginKey() async {
    currentKey =
        '00000000-0000-4000-8000-${_nextKey.toString().padLeft(12, '0')}';
    _nextKey++;
    return currentKey;
  }
}
