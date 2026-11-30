import 'package:flutter_test/flutter_test.dart';
import 'package:lazeyka/core/vpn.dart';

void main() {
  test('deeplinkUrl', () {
    expect(
      Vpn.deeplinkUrl(
        'lazeyka://add?url=https%3A%2F%2Fdapfgihpgoufr.xyz%3A2096%2Fsub%2Fabc',
      ),
      'https://dapfgihpgoufr.xyz:2096/sub/abc',
    );
    expect(
      Vpn.deeplinkUrl(' lazeyka://add?url=vless%3A%2F%2Fx%40h%3A443 '),
      'vless://x@h:443',
    );
    expect(Vpn.deeplinkUrl('lazeyka://add?url='), isNull);
    expect(Vpn.deeplinkUrl('lazeyka://other?url=x'), isNull);
    expect(Vpn.deeplinkUrl('https://add?url=x'), isNull);
    expect(Vpn.deeplinkUrl('--some-flag'), isNull);
  });
}
