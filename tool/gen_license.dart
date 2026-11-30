// Utility CLI for generating Ed25519 keypairs and device-bound FST2 offline
// license keys. Run from repo root:
//   fvm dart run --packages=.dart_tool/package_config.json tool/gen_license.dart --device DEV-XXXX-XXXX-XXXX-XXXX --plan pro
//   fvm dart run --packages=.dart_tool/package_config.json tool/gen_license.dart --keygen
// ignore_for_file: avoid_print, depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';

Future<void> main(List<String> args) async {
  if (args.contains('--keygen')) {
    final algo = Ed25519();
    final kp = await algo.newKeyPair();
    final priv = await kp.extractPrivateKeyBytes();
    final pub = await kp.extractPublicKey();
    print(
      'Private key (keep secret!): ${base64Url.encode(priv).replaceAll('=', '')}',
    );
    print(
      'Public key (put in OfflineLicenseVerifier): ${base64Url.encode(pub.bytes).replaceAll('=', '')}',
    );
    return;
  }

  final deviceArg = _readFlag(args, '--device');
  final plan = _readFlag(args, '--plan') ?? 'pro';
  final daysStr = _readFlag(args, '--days');
  final privateKey =
      _readFlag(args, '--private-key') ??
      Platform.environment['FST_LICENSE_PRIVATE_KEY'];

  if (privateKey == null || privateKey.trim().isEmpty) {
    stderr.writeln(
      'Missing private key. Pass --private-key <key> or set FST_LICENSE_PRIVATE_KEY.',
    );
    exitCode = 64;
    return;
  }

  if (plan != 'pro' && plan != 'enterprise' && plan != 'free') {
    stderr.writeln(
      'Invalid --plan "$plan". Expected: free, pro, or enterprise.',
    );
    exitCode = 64;
    return;
  }

  final normalizedDid = deviceArg == null
      ? null
      : _normalizeDeviceId(deviceArg);
  DateTime? expiresAt;
  if (daysStr != null) {
    final days = int.tryParse(daysStr);
    if (days == null || days <= 0) {
      stderr.writeln('Invalid --days "$daysStr". Expected a positive integer.');
      exitCode = 64;
      return;
    }
    expiresAt = DateTime.now().toUtc().add(Duration(days: days));
  }

  final payload = <String, Object?>{
    'plan': plan,
    if (normalizedDid != null && normalizedDid.isNotEmpty) 'did': normalizedDid,
    if (expiresAt != null) 'exp': expiresAt.toIso8601String(),
  };
  final payloadB64 = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  final message = 'FST2.$payloadB64';

  final algo = Ed25519();
  final seed = base64Url.decode(base64Url.normalize(privateKey));
  final keyPair = await algo.newKeyPairFromSeed(seed);
  final sig = await algo.sign(utf8.encode(message), keyPair: keyPair);
  final sigB64 = base64Url.encode(sig.bytes).replaceAll('=', '');

  print('$message.$sigB64');
}

String? _readFlag(List<String> args, String name) {
  for (var i = 0; i < args.length; i++) {
    if (args[i] == name && i + 1 < args.length) {
      return args[i + 1];
    }
    if (args[i].startsWith('$name=')) {
      return args[i].substring(name.length + 1);
    }
  }
  return null;
}

String _normalizeDeviceId(String input) {
  var cleaned = input.trim().toUpperCase();
  if (cleaned.startsWith('DEV-')) {
    cleaned = cleaned.substring(4);
  }
  return cleaned.replaceAll('-', '').replaceAll(' ', '');
}
