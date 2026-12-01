
import 'dart:convert';

enum Sa7biHeroChatStickerType {
  animatedGif,
  threeDimensional,
  staticImage,
}

/// رسالة ملصق تحمل معرّف الملصق فقط.
class Sa7biHeroChatSticker {
  const Sa7biHeroChatSticker({
    required this.id,
    required this.title,
    required this.assetPath,
    required this.type,
    this.animationName,
  });

  final String id;
  final String title;
  final String assetPath;
  final Sa7biHeroChatStickerType type;
  final String? animationName;

  bool get isThreeDimensional =>
      type == Sa7biHeroChatStickerType.threeDimensional;

  static const String messagePrefix = 'SA7BI_HERO_STICKER_V1:';

  String toMessageText() {
    final payload = jsonEncode(<String, dynamic>{
      'version': 1,
      'stickerId': id,
    });

    final encoded =
        base64Url.encode(utf8.encode(payload)).replaceAll('=', '');

    return '$messagePrefix$encoded';
  }

  static Sa7biHeroChatSticker? tryParse(String value) {
    if (!value.startsWith(messagePrefix)) return null;

    final encoded = value.substring(messagePrefix.length).trim();

    if (encoded.isEmpty || encoded.length > 512) return null;

    try {
      final decoded = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(encoded))),
      );

      if (decoded is! Map || decoded['version'] != 1) return null;

      final id = decoded['stickerId'];

      if (id is! String) return null;

      return Sa7biHeroChatStickerCatalog.byId[id];
    } catch (_) {
      return null;
    }
  }
}

class Sa7biHeroChatStickerCatalog {
  Sa7biHeroChatStickerCatalog._();

  /// الملصقات المتحركة القديمة الموجودة في المشروع.
  static const List<Sa7biHeroChatSticker> animatedGifs =
      <Sa7biHeroChatSticker>[
    Sa7biHeroChatSticker(
      id: 'gif_hello',
      title: 'ترحيب',
      assetPath: 'assets/3d/hero_hello(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: 'gif_power',
      title: 'قوة',
      assetPath: 'assets/3d/hero_power(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: 'gif_idle',
      title: 'استعداد',
      assetPath: 'assets/3d/hero_idle(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: 'gif_smile',
      title: 'ابتسامة',
      assetPath: 'assets/3d/hero_smile(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: 'gif_sad',
      title: 'حزن',
      assetPath: 'assets/3d/hero_sad(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: 'gif_surprise',
      title: 'دهشة',
      assetPath: 'assets/3d/hero_surprise.gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: 'gif_angry',
      title: 'غضب',
      assetPath: 'assets/3d/hero_angry(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: 'gif_wink',
      title: 'غمزة',
      assetPath: 'assets/3d/hero_wink.gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: 'gif_blink',
      title: 'رمشة',
      assetPath: 'assets/3d/hero_blink.gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
  ];

  /// GIFs الجديدة من حزمة المرحلة الأولى.
  static const List<Sa7biHeroChatSticker> phase1AnimatedGifs =
      <Sa7biHeroChatSticker>[
    Sa7biHeroChatSticker(
      id: 'phase1_chest_energy',
      title: 'طاقة HERO',
      assetPath:
          'assets/3d/hero_identity/gifs/hero_chest_energy_pulse.gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: 'phase1_icon_idle',
      title: 'أيقونة HERO',
      assetPath:
          'assets/3d/hero_identity/gifs/hero_icon_energy_idle.gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
  ];

  /// الصور الثابتة الجديدة من حزمة المرحلة الأولى.
  static const List<Sa7biHeroChatSticker> staticImages =
      <Sa7biHeroChatSticker>[
    Sa7biHeroChatSticker(
      id: 'phase1_full_identity',
      title: 'HERO كامل',
      assetPath:
          'assets/3d/hero_identity/stickers/hero_full_identity.png',
      type: Sa7biHeroChatStickerType.staticImage,
    ),
    Sa7biHeroChatSticker(
      id: 'phase1_upper_body',
      title: 'HERO العلوي',
      assetPath:
          'assets/3d/hero_identity/stickers/hero_upper_body.png',
      type: Sa7biHeroChatStickerType.staticImage,
    ),
    Sa7biHeroChatSticker(
      id: 'phase1_face_shield',
      title: 'الوجه والدرع',
      assetPath:
          'assets/3d/hero_identity/stickers/hero_face_and_shield.png',
      type: Sa7biHeroChatStickerType.staticImage,
    ),
    Sa7biHeroChatSticker(
      id: 'phase1_greeting',
      title: 'ترحيب HERO',
      assetPath:
          'assets/3d/hero_identity/stickers/hero_greeting_base.png',
      type: Sa7biHeroChatStickerType.staticImage,
    ),
  ];

  /// جميع الملصقات التي تظهر في نافذة الاختيار.
  static final List<Sa7biHeroChatSticker> pickerStickers =
      List<Sa7biHeroChatSticker>.unmodifiable(
    <Sa7biHeroChatSticker>[
      ...animatedGifs,
      ...phase1AnimatedGifs,
      ...staticImages,
    ],
  );

  /// لا نعرض GIF على أنها مجسم GLB ثلاثي الأبعاد.
  static const List<Sa7biHeroChatSticker> threeDimensional =
      <Sa7biHeroChatSticker>[];

  /// توافق رجعي مع الرسائل القديمة.
  static const List<Sa7biHeroChatSticker> _legacyGifAliases =
      <Sa7biHeroChatSticker>[
    Sa7biHeroChatSticker(
      id: '3d_hello',
      title: 'ترحيب',
      assetPath: 'assets/3d/hero_hello(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: '3d_power',
      title: 'قوة',
      assetPath: 'assets/3d/hero_power(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: '3d_idle',
      title: 'استعداد',
      assetPath: 'assets/3d/hero_idle(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: '3d_smile',
      title: 'ابتسامة',
      assetPath: 'assets/3d/hero_smile(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: '3d_sad',
      title: 'حزن',
      assetPath: 'assets/3d/hero_sad(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: '3d_surprise',
      title: 'دهشة',
      assetPath: 'assets/3d/hero_surprise.gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: '3d_angry',
      title: 'غضب',
      assetPath: 'assets/3d/hero_angry(3).gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: '3d_wink',
      title: 'غمزة',
      assetPath: 'assets/3d/hero_wink.gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
    Sa7biHeroChatSticker(
      id: '3d_blink',
      title: 'رمشة',
      assetPath: 'assets/3d/hero_blink.gif',
      type: Sa7biHeroChatStickerType.animatedGif,
    ),
  ];

  /// محفوظة لعرض الرسائل القديمة فقط.
  static const List<Sa7biHeroChatSticker> founderPortraits =
      <Sa7biHeroChatSticker>[
    Sa7biHeroChatSticker(
      id: 'founder_portrait',
      title: 'مؤسس صاحبي AI',
      assetPath: 'file_00000000b58881f4b9d70abfa1298442.png',
      type: Sa7biHeroChatStickerType.staticImage,
    ),
  ];

  static final List<Sa7biHeroChatSticker> all =
      List<Sa7biHeroChatSticker>.unmodifiable(
    <Sa7biHeroChatSticker>[
      ...pickerStickers,
      ..._legacyGifAliases,
      ...founderPortraits,
    ],
  );

  static final Map<String, Sa7biHeroChatSticker> byId =
      Map<String, Sa7biHeroChatSticker>.unmodifiable(
    <String, Sa7biHeroChatSticker>{
      for (final sticker in all) sticker.id: sticker,
    },
  );
}
