import 'dart:convert';

enum Sa7biHeroChatStickerType {
  animatedGif,
  threeDimensional,
  staticImage,
}

/// الرسالة تحمل معرّف الملصق فقط؛ ملف العرض يُختار من الكتالوج الرسمي.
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

/// الكتالوج الرسمي الوحيد لـHERO.
///
/// الهوية ثابتة: وجه المؤسس + الدرع + كلمة «صاحبي».
/// الاختلاف المسموح هو التعبير والحركة فقط؛ لا توجد شخصية أو بدلة بديلة.
class Sa7biHeroChatStickerCatalog {
  Sa7biHeroChatStickerCatalog._();

  static const Sa7biHeroChatSticker identity = Sa7biHeroChatSticker(
    id: 'hero_identity',
    title: 'HERO الرسمي',
    assetPath:
        'assets/3d/hero_identity/stickers/hero_full_identity.png',
    type: Sa7biHeroChatStickerType.staticImage,
  );

  static const Sa7biHeroChatSticker faceAndShield =
      Sa7biHeroChatSticker(
    id: 'hero_face_shield',
    title: 'وجه HERO والدرع',
    assetPath:
        'assets/3d/hero_identity/stickers/hero_face_and_shield.png',
    type: Sa7biHeroChatStickerType.staticImage,
  );

  static const Sa7biHeroChatSticker khalasanaIcon =
      Sa7biHeroChatSticker(
    id: 'hero_khalasana_icon',
    title: 'أيقونة خلّصانة',
    assetPath:
        'assets/3d/hero_identity/icons/hero_khalasana_icon_512.png',
    type: Sa7biHeroChatStickerType.staticImage,
  );

  static const Sa7biHeroChatSticker chestEnergy =
      Sa7biHeroChatSticker(
    id: 'hero_chest_energy',
    title: 'طاقة الدرع',
    assetPath:
        'assets/3d/hero_identity/gifs/hero_chest_energy_pulse.gif',
    type: Sa7biHeroChatStickerType.animatedGif,
    animationName: 'Hero_Chest_Energy_Pulse',
  );

  static const Sa7biHeroChatSticker iconEnergy =
      Sa7biHeroChatSticker(
    id: 'hero_icon_energy',
    title: 'حركة أيقونة HERO',
    assetPath:
        'assets/3d/hero_identity/gifs/hero_icon_energy_idle.gif',
    type: Sa7biHeroChatStickerType.animatedGif,
    animationName: 'Hero_Icon_Energy_Idle',
  );

  /// العناصر المعروضة للمستخدم: كلها من الهوية الرسمية المعتمدة.
  static const List<Sa7biHeroChatSticker> pickerStickers =
      <Sa7biHeroChatSticker>[
    identity,
    faceAndShield,
    khalasanaIcon,
    chestEnergy,
    iconEnergy,
  ];

  /// لا ندّعي أن GIF هو مجسم GLB تفاعلي.
  static const List<Sa7biHeroChatSticker> threeDimensional =
      <Sa7biHeroChatSticker>[];

  /// معرّفات الرسائل القديمة تُحوّل إلى أصول الهوية الجديدة،
  /// حتى لا نحتاج إلى إبقاء ملفات HERO القديمة داخل التطبيق.
  static const Map<String, String> _legacyIdAliases =
      <String, String>{
    'gif_hello': 'hero_identity',
    'gif_power': 'hero_chest_energy',
    'gif_idle': 'hero_icon_energy',
    'gif_smile': 'hero_face_shield',
    'gif_sad': 'hero_face_shield',
    'gif_surprise': 'hero_face_shield',
    'gif_angry': 'hero_face_shield',
    'gif_wink': 'hero_face_shield',
    'gif_blink': 'hero_face_shield',
    '3d_hello': 'hero_identity',
    '3d_power': 'hero_chest_energy',
    '3d_idle': 'hero_icon_energy',
    '3d_smile': 'hero_face_shield',
    '3d_sad': 'hero_face_shield',
    '3d_surprise': 'hero_face_shield',
    '3d_angry': 'hero_face_shield',
    '3d_wink': 'hero_face_shield',
    '3d_blink': 'hero_face_shield',
    'phase1_full_identity': 'hero_identity',
    'phase1_face_shield': 'hero_face_shield',
    'phase1_icon_idle': 'hero_icon_energy',
    'phase1_chest_energy': 'hero_chest_energy',
  };

  static final Map<String, Sa7biHeroChatSticker> byId =
      Map<String, Sa7biHeroChatSticker>.unmodifiable(
    <String, Sa7biHeroChatSticker>{
      for (final sticker in pickerStickers) sticker.id: sticker,
      for (final entry in _legacyIdAliases.entries)
        entry.key: _canonicalById(entry.value),
    },
  );

  static Sa7biHeroChatSticker _canonicalById(String id) {
    for (final sticker in pickerStickers) {
      if (sticker.id == id) return sticker;
    }
    return identity;
  }

  /// للتوافق مع واجهات الاختيار القديمة التي تقرأ all.
  static const List<Sa7biHeroChatSticker> all = pickerStickers;
}
