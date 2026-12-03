// Provides the protected installation identity used by the journal origin
// registry and delegates platform persistence to Android or Windows.

import 'package:flutter/services.dart';

abstract interface class InstallationIdentityStore {
  Future<String> getOrCreateOriginKey();
  Future<String> replaceOriginKey();
}

class MethodChannelInstallationIdentityStore
    implements InstallationIdentityStore {
  static const _channelName = 'polyrutina/installation_identity';
  static final _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final MethodChannel _channel;

  const MethodChannelInstallationIdentityStore({
    MethodChannel channel = const MethodChannel(_channelName),
  }) : _channel = channel;

  @override
  Future<String> getOrCreateOriginKey() => _invoke('getOrCreateOriginKey');

  @override
  Future<String> replaceOriginKey() => _invoke('replaceOriginKey');

  Future<String> _invoke(String method) async {
    final value = await _channel.invokeMethod<String>(method);
    if (value == null || !_uuidPattern.hasMatch(value)) {
      throw FormatException(
        'The platform returned an invalid journal origin UUID.',
        value,
      );
    }
    return value.toLowerCase();
  }
}
