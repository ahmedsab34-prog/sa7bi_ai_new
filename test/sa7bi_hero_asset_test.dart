
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Official Sa7bi HERO identity assets are bundled', () async {
    const pngAssets = <String>[
      'assets/3d/hero_identity/stickers/hero_full_identity.png',
      'assets/3d/hero_identity/stickers/hero_face_and_shield.png',
      'assets/3d/hero_identity/icons/hero_khalasana_icon_1024.png',
      'assets/3d/hero_identity/icons/hero_khalasana_icon_512.png',
      'assets/3d/hero_identity/icons/hero_khalasana_icon_192.png',
    ];

    const gifAssets = <String>[
      'assets/3d/hero_identity/gifs/hero_chest_energy_pulse.gif',
      'assets/3d/hero_identity/gifs/hero_icon_energy_idle.gif',
    ];

    for (final asset in pngAssets) {
      final data = await rootBundle.load(asset);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );

      expect(bytes.length, greaterThan(1000), reason: asset);

      expect(
        bytes.take(8).toList(),
        [137, 80, 78, 71, 13, 10, 26, 10],
        reason: '$asset must be a valid PNG.',
      );
    }

    for (final asset in gifAssets) {
      final data = await rootBundle.load(asset);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );

      expect(bytes.length, greaterThan(1000), reason: asset);

      final signature = String.fromCharCodes(bytes.take(6));
      expect(
        signature == 'GIF87a' || signature == 'GIF89a',
        isTrue,
        reason: '$asset must be a valid GIF.',
      );
    }
  });
}
