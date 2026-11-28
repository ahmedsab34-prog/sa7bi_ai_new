
import 'dart:convert';

enum Sa7biHeroChatStickerType {
  animatedGif,
  threeDimensional,
  staticImage,
}

/// رسالة ملصق تحمل معرّف الملصق فقط؛ لا يُرفع ملف GIF أو GLB للخادم.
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

  /// هذه هي الملصقات الجديدة التي تظهر للمستخدم: تسعة ملصقات HERO فقط.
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

  /// لا نعرض GIF على أنها مجسمات GLB ثلاثية الأبعاد.
  /// أبقينا القائمة موجودة لتوافق أي كود قديم يشير إليها.
  static const List<Sa7biHeroChatSticker> threeDimensional =
      <Sa7biHeroChatSticker>[];

  /// توافق رجعي: الرسائل القديمة ذات معرّفات 3d_* ستظل تظهر كـ GIF
  /// صحيحة، من دون الادعاء بأنها حركات GLB فعلية.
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

  /// محفوظة فقط لعرض الرسائل القديمة التي أُرسلت قبل إزالة تبويب المؤسس.
  /// لا تُعرض هذه الصورة في نافذة اختيار الملصقات الجديدة.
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
      ...animatedGifs,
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
