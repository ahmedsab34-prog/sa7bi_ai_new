
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Founder profile HERO portrait asset is bundled', () async {
    const founderHeroAsset =
        'assets/3d/hero_identity/stickers/hero_full_identity.png';

    final data = await rootBundle.load(founderHeroAsset);

    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );

    expect(
      bytes.length,
      greaterThan(1000),
      reason: 'Founder HERO portrait must not be removed.',
    );

    expect(
      bytes.take(8).toList(),
      [137, 80, 78, 71, 13, 10, 26, 10],
      reason: 'Founder HERO portrait must be a valid PNG.',
    );
  });
}
