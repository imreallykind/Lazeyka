import 'package:flutter_test/flutter_test.dart';
import 'package:lazeyka/core/app_log.dart';

void main() {
  // "Отправить логи" and the config preview: an AmneziaWG/WireGuard outbound
  // carries the client's private key as "secretKey".
  test('wireguard keys are masked', () {
    const text =
        '{"secretKey": "aGVsbG8=", "preSharedKey": "cHNr", "publicKey": "cHVi", "mtu": 1280}';
    expect(
      maskSecrets(text),
      '{"secretKey": "***", "preSharedKey": "***", "publicKey": "***", "mtu": 1280}',
    );
  });
}
