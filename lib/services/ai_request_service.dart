
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import 'ai_news_service.dart';
import 'sa7bi_network_client.dart';

/// نقطة الاتصال الموحدة بخدمات الذكاء الاصطناعي.
class AiRequestService {
  AiRequestService._();

  static const String base = AppConfig.backendBaseUrl;
  static const String chatEndpoint = AppConfig.aiChatEndpoint;
  static const String imageEndpoint = AppConfig.imageGenerationEndpoint;
  static const String creditsEndpoint = '$base/v1/credits';

  static const String deviceIdHeader = 'X-Sa7bi-Device-Id';
  static const String requestIdHeader = 'X-Sa7bi-Request-Id';
  static const String _deviceIdStorageKey = 'sa7bi_ai_device_id';

  static Future<String>? _deviceIdFuture;

  static const int maxHistory = AppConfig.maximumContextMessages;
  static const int maxImageBytes =
      AppConfig.maximumImageSizeMb * 1024 * 1024;
  static const int maxVideoFrames = AppConfig.maximumVideoFrames;
  static const int maxVideoTotalBytes = 5 * 1024 * 1024;
  static const int maxImageGenerationTotalBytes = 6 * 1024 * 1024;
  static const int maxImageGenerationImages = 4;

  static const Duration connectionTimeout =
      Duration(seconds: AppConfig.networkTimeoutSeconds);

  // مهلة أطول للشبكات البطيئة دون إعادة إرسال طلب AI تلقائيًا.
  static const Duration chatTimeout = Duration(seconds: 150);
  static const Duration imageTimeout = Duration(seconds: 240);

  static Future<String> getDeviceId() async {
    final existingFuture = _deviceIdFuture;
    if (existingFuture != null) return existingFuture;

    final future = _loadOrCreateDeviceId();
    _deviceIdFuture = future;

    try {
      return await future;
    } catch (_) {
      _deviceIdFuture = null;
      rethrow;
    }
  }

  static Future<String> _loadOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceIdStorageKey);

    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }

    final generated = _generateId(prefix: 'sa7bi_device');
    await prefs.setString(_deviceIdStorageKey, generated);
    return generated;
  }

  static String _generateId({required String prefix}) {
    final random = Random.secure();
    final timestamp = DateTime.now()
        .toUtc()
        .microsecondsSinceEpoch
        .toRadixString(16);

    final randomPart = List<String>.generate(
      5,
      (_) => random
          .nextInt(0x1000000)
          .toRadixString(16)
          .padLeft(6, '0'),
    ).join();

    return '$prefix-$timestamp-$randomPart';
  }

  static String _newRequestId() =>
      _generateId(prefix: 'sa7bi_request');

  /// يحدد نوع الصورة من ترويسة الملف بدل افتراض أن كل الصور JPEG.
  static String? _imageMimeType(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }

    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }

    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }

    return null;
  }

  /// يبني Data URL بنوع الصورة الحقيقي.
  static String _imageDataUrl(Uint8List bytes) {
    final mimeType = _imageMimeType(bytes);

    if (mimeType == null) {
      throw const AiRequestException(
        'صيغة الصورة غير مدعومة. استخدم صورة JPG أو PNG أو WebP.',
      );
    }

    return 'data:$mimeType;base64,${base64Encode(bytes)}';
  }

  /// إنشاء Request ID جديد لعملية واحدة.
  ///
  /// يجب الاحتفاظ بنفس القيمة عند إعادة المحاولة الآمنة
  /// للطلب نفسه، وعدم إنشاء قيمة جديدة أثناء إعادة المحاولة.
  static String createRequestId() => _newRequestId();

  static Future<BackendConnectionResult> checkBackend() async {
    try {
      final response = await Sa7biNetworkClient.client
          .get(
            Uri.parse(AppConfig.backendHealthEndpoint),
            headers: const {
              'Cache-Control': 'no-cache',
              'Pragma': 'no-cache',
            },
          )
          .timeout(connectionTimeout);

      final data = _decodeMap(response.body);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return BackendConnectionResult.failure(
          'الخادم رجع حالة HTTP ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }

      if (data == null) {
        return const BackendConnectionResult.failure(
          'الخادم رجع ردًا غير مفهوم.',
        );
      }

      if (data['ok'] != true) {
        return BackendConnectionResult.failure(
          data['error']?.toString() ?? 'الخادم غير جاهز حاليًا.',
          statusCode: response.statusCode,
        );
      }

      return BackendConnectionResult.success(
        version: data['backendVersion']?.toString(),
        statusCode: response.statusCode,
      );
    } on TimeoutException {
      return const BackendConnectionResult.failure(
        'الاتصال بخادم صاحبي استغرق وقتًا أطول من اللازم.',
      );
    } on http.ClientException catch (error) {
      return BackendConnectionResult.failure(
        'تعذر الاتصال بخادم صاحبي: ${error.message}',
      );
    } catch (error) {
      return BackendConnectionResult.failure(_connectionError(error));
    }
  }

  static Future<ServerCreditsResult> getCredits() async {
    final deviceId = await getDeviceId();

    try {
      final response = await Sa7biNetworkClient.client
          .get(
            Uri.parse(creditsEndpoint),
            headers: {
              'Accept': 'application/json',
              'Cache-Control': 'no-cache',
              'Pragma': 'no-cache',
              deviceIdHeader: deviceId,
            },
          )
          .timeout(connectionTimeout);

      final data = _decodeMap(response.body);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiRequestException(
          _serverError(response.statusCode, data),
          statusCode: response.statusCode,
        );
      }

      if (data == null) {
        throw const AiRequestException(
          'رد خدمة الرصيد غير مفهوم.',
        );
      }

      if (data['ok'] != true) {
        throw AiRequestException(
          _errorFromData(
            data,
            fallback: 'تعذر قراءة رصيد صاحبي حاليًا.',
          ),
          statusCode: response.statusCode,
        );
      }

      return ServerCreditsResult.fromMap(
        _extractCreditMap(data),
        deviceId: deviceId,
      );
    } on AiRequestException {
      rethrow;
    } on TimeoutException {
      throw const AiRequestException(
        'الاتصال بخدمة الرصيد استغرق وقتًا أطول من اللازم.',
      );
    } on http.ClientException catch (error) {
      throw AiRequestException(
        'تعذر الاتصال بخدمة الرصيد: ${error.message}',
      );
    } catch (error) {
      throw AiRequestException(_connectionError(error));
    }
  }

  static Map<String, dynamic> _extractCreditMap(
    Map<String, dynamic> data,
  ) {
    final direct = data['credits'];
    if (direct is Map) {
      return Map<String, dynamic>.from(direct);
    }
    return data;
  }

  static String? _newsCategoryForService(String? serviceTitle) {
    final title = (serviceTitle ?? '').trim().toLowerCase();

    if (title.contains('الرياضة والمباريات') ||
        title.contains('sports_news')) {
      return 'sports';
    }

    if (title.contains('الترفيه والمنوعات') ||
        title.contains('entertainment')) {
      return 'entertainment';
    }

    if (title.contains('التكنولوجيا والابتكار') ||
        title.contains('technology')) {
      return 'technology';
    }

    return null;
  }

  static bool _asksForCurrentCategoryNews(
    String prompt,
    String category,
  ) {
    final expression = switch (category) {
      'sports' => RegExp(
          r'(خبر|أخبار|مباراة|ماتش|نتيجة|نتائج|ترتيب|الدوري|بطولة|انتقال|هداف|مواعيد|جدول|اليوم|الآن|مباشر|عاجل|latest|news|score|match|fixture|transfer|standings)',
          caseSensitive: false,
        ),
      'entertainment' => RegExp(
          r'(خبر|أخبار|ترند|مسلسل|فيلم|سينما|ممثل|ممثلة|مغني|مغنية|ألبوم|حفلة|مهرجان|عرض|إصدار|اليوم|الآن|latest|news|trending|movie|series|album|concert)',
          caseSensitive: false,
        ),
      'technology' => RegExp(
          r'(خبر|أخبار|تحديث|إصدار|نسخة|جديد|جديدة|الآن|اليوم|ذكاء اصطناعي|تقنية|تكنولوجيا|ابتكار|جهاز|هاتف|معالج|ثغرة|latest|news|update|release|technology|tech|device|phone|security)',
          caseSensitive: false,
        ),
      _ => RegExp(r'(?!)'),
    };

    return expression.hasMatch(prompt);
  }

  static Future<String?> _loadCategoryNewsContext({
    required String? serviceTitle,
    required String prompt,
  }) async {
    final category = _newsCategoryForService(serviceTitle);

    if (category == null ||
        !_asksForCurrentCategoryNews(prompt, category)) {
      return null;
    }

    try {
      final items = await AiNewsService.getNews(
        category: category,
        forceRefresh: true,
        timeout: const Duration(seconds: 8),
      );

      if (items.isEmpty) {
        return 'لم تصل أخبار حديثة قابلة للتحقق من مصادر هذا التخصص الآن. '
            'لا تخترع خبرًا أو نتيجة أو موعدًا، وقل للمستخدم بوضوح إن '
            'مصادر الأخبار غير متاحة حاليًا.';
      }

      final selected = items.take(5).toList(growable: false);
      final newsLines = <String>[];

      for (final item in selected) {
        final parsedDate = AiNewsService.parseNewsDate(item.pubDate);
        final dateLabel = parsedDate == null
            ? 'تاريخ النشر غير متاح'
            : parsedDate.toLocal().toString();

        newsLines.add(
          '- ${item.title}\n'
          '  المصدر: ${item.source}\n'
          '  تاريخ النشر: $dateLabel\n'
          '  الرابط: ${item.link}',
        );
      }

      return 'مصادر أخبار حديثة مرتبطة بالتخصص المختار. '
          'هذه بيانات عناوين وروابط وتواريخ فقط؛ لا تستنتج تفاصيل '
          'غير موجودة فيها، ولا تعتبرها نتائج مباشرة لحظة بلحظة. '
          'اذكر تاريخ الخبر ومصدره، وافصل بين الخبر المؤكد والرأي.\n'
          '${newsLines.join('\n')}';
    } catch (_) {
      return 'تعذر الاتصال بمصادر الأخبار الحديثة لهذا التخصص. '
          'لا تعرض معلومات قديمة على أنها جديدة ولا تخمن نتائج أو مواعيد.';
    }
  }

  static Future<String> getResponse({
    required String prompt,
    String? serviceContext,
    String? serviceTitle,
    List<Map<String, String>> history = const [],
    String? requestId,
  }) async {
    final text = prompt.trim();

    if (text.isEmpty) return 'قول لي يا صاحبي 😊';

    if (text.length > AppConfig.maximumMessageCharacters) {
      throw const AiRequestException(
        'الرسالة طويلة جدًا. حاول تقسيمها إلى أكثر من رسالة.',
      );
    }

    final validHistory = history.where(
      (item) =>
          (item['role'] == 'user' ||
              item['role'] == 'assistant') &&
          (item['content'] ?? '').trim().isNotEmpty,
    ).toList();

    final start = validHistory.length > maxHistory
        ? validHistory.length - maxHistory
        : 0;

    final messages = <Map<String, String>>[];

    for (final item in validHistory.sublist(start)) {
      final role = item['role'];
      final content = item['content']?.trim();

      if (role == null || content == null || content.isEmpty) {
        continue;
      }

      messages.add({'role': role, 'content': content});
    }

    messages.add({'role': 'user', 'content': text});

    final categoryNewsContext = await _loadCategoryNewsContext(
      serviceTitle: serviceTitle,
      prompt: text,
    );

    final contextParts = <String>[
      if (serviceContext != null && serviceContext.trim().isNotEmpty)
        serviceContext.trim(),
      if (categoryNewsContext != null &&
          categoryNewsContext.trim().isNotEmpty)
        categoryNewsContext.trim(),
    ];

    final effectiveServiceContext =
        contextParts.isEmpty ? null : contextParts.join('\n\n');

    final body = <String, dynamic>{'messages': messages};
    _addServiceData(
      body,
      serviceTitle: serviceTitle,
      serviceContext: effectiveServiceContext,
    );

    final response = await _post(
      chatEndpoint,
      body: body,
      timeout: chatTimeout,
      requestId: requestId,
    );

    return _readAnswer(response);
  }

  static Future<String> analyzeImage({
    required XFile file,
    String prompt =
        'حلل الصورة المرسلة بدقة وباختصار، واذكر الأشياء المهمة الظاهرة فيها.',
    String? serviceContext,
    String? serviceTitle,
    String? requestId,
  }) async {
    final bytes = await file.readAsBytes();

    if (bytes.isEmpty) {
      throw const AiRequestException('الصورة لم يتم قراءتها.');
    }

    if (bytes.length > maxImageBytes) {
      throw const AiRequestException(
        'الصورة كبيرة جدًا. ابعت صورة أصغر من 5 ميجابايت.',
      );
    }

    return analyzeImageBytes(
      bytes,
      prompt: prompt,
      serviceContext: serviceContext,
      serviceTitle: serviceTitle,
      requestId: requestId,
    );
  }

  static Future<String> analyzeImageBytes(
    Uint8List bytes, {
    String prompt = 'حلل الصورة المرسلة بدقة وباختصار.',
    String? serviceContext,
    String? serviceTitle,
    String? requestId,
  }) async {
    if (bytes.isEmpty) {
      throw const AiRequestException('الصورة فارغة.');
    }

    if (bytes.length > maxImageBytes) {
      throw const AiRequestException('الصورة كبيرة جدًا.');
    }

    return analyzeImages(
      <Uint8List>[bytes],
      prompt: prompt,
      serviceContext: serviceContext,
      serviceTitle: serviceTitle,
      requestId: requestId,
    );
  }

  static Future<String> analyzeImages(
    List<Uint8List> images, {
    String prompt =
        'حلل الصور المرفقة معًا بدقة. اشرح ما يظهر فيها، واذكر أي نصوص أو أشخاص أو أدوات أو أشياء مهمة. لا تخمن ما لا يظهر بوضوح.',
    String? serviceContext,
    String? serviceTitle,
    String? requestId,
  }) async {
    return _analyzeImageCollection(
      images,
      prompt: prompt,
      serviceContext: serviceContext,
      serviceTitle: serviceTitle,
      isVideoAnalysis: false,
      requestId: requestId,
    );
  }

  static Future<String> analyzeVideoFrames(
    List<Uint8List> frames, {
    String prompt =
        'هذه لقطات مستخرجة من فيديو أرسله المستخدم. حلل اللقطات معًا وحاول فهم تسلسل ما يحدث بينها. اذكر الأشياء والأشخاص والأدوات والنصوص الظاهرة. إذا كانت معلومة غير واضحة، صرّح بذلك ولا تخمن.',
    String? serviceContext,
    String? serviceTitle,
    String? requestId,
  }) async {
    return _analyzeImageCollection(
      frames,
      prompt: prompt,
      serviceContext: serviceContext,
      serviceTitle: serviceTitle,
      isVideoAnalysis: true,
      requestId: requestId,
    );
  }

  static Future<String> _analyzeImageCollection(
    List<Uint8List> images, {
    required String prompt,
    required String? serviceContext,
    required String? serviceTitle,
    required bool isVideoAnalysis,
    String? requestId,
  }) async {
    if (images.isEmpty) {
      throw AiRequestException(
        isVideoAnalysis
            ? 'لم يتم استخراج أي صورة للتحليل.'
            : 'لم يتم إرسال أي صورة للتحليل.',
      );
    }

    final selected = images
        .where((image) => image.isNotEmpty)
        .take(maxVideoFrames)
        .toList();

    if (selected.isEmpty) {
      throw const AiRequestException(
        'لم نستطع تجهيز الصور للتحليل.',
      );
    }

    var totalBytes = 0;
    for (final image in selected) {
      if (image.length > maxImageBytes) {
        throw const AiRequestException('إحدى الصور كبيرة جدًا.');
      }

      totalBytes += image.length;
      if (totalBytes > maxVideoTotalBytes) {
        throw const AiRequestException(
          'حجم البيانات المرسلة كبير جدًا. حاول إرسال صور أقل أو فيديو أقصر.',
        );
      }
    }

    final imageDataUrls = <String>[];
    for (final image in selected) {
      imageDataUrls.add(_imageDataUrl(image));
    }

    var finalPrompt = prompt.trim();
    if (finalPrompt.isEmpty) {
      finalPrompt = isVideoAnalysis
          ? 'حلل لقطات الفيديو المرفقة بدقة.'
          : 'حلل الصور المرفقة بدقة.';
    }

    if (serviceContext != null && serviceContext.trim().isNotEmpty) {
      finalPrompt =
          'سياق الخدمة:\n${serviceContext.trim()}\n\n'
          'تعليمات التحليل:\n$finalPrompt';
    }

    final body = <String, dynamic>{
      'messages': [
        {'role': 'user', 'content': finalPrompt},
      ],
      'imageDataUrls': imageDataUrls,
    };

    if (isVideoAnalysis) body['videoAnalysis'] = true;

    _addServiceData(
      body,
      serviceTitle: serviceTitle,
    );

    final response = await _post(
      chatEndpoint,
      body: body,
      timeout: imageTimeout,
      requestId: requestId,
    );

    return _readAnswer(response);
  }

  static Future<String> generateImage({
    required String prompt,
    String? serviceContext,
    String? serviceTitle,
    List<Uint8List> images = const [],
    String aspectRatio = '1:1',
    String imageSize = '1K',
    String? requestId,
  }) async {
    final cleanPrompt = prompt.trim();

    if (cleanPrompt.isEmpty) {
      throw const AiRequestException('اكتب وصف الصورة أولًا.');
    }

    if (cleanPrompt.length > 6000) {
      throw const AiRequestException('وصف الصورة طويل جدًا.');
    }

    final body = <String, dynamic>{
      'prompt': cleanPrompt,
      'aspectRatio': aspectRatio,
      'imageSize': imageSize,
    };

    final imageDataUrls = <String>[];
    var totalImageBytes = 0;

    for (final image in images
        .where((item) => item.isNotEmpty)
        .take(maxImageGenerationImages)) {
      if (image.length > maxImageBytes) {
        throw const AiRequestException(
          'إحدى الصور كبيرة جدًا. الحد الأقصى للصورة الواحدة هو 5 ميجابايت.',
        );
      }

      totalImageBytes += image.length;
      if (totalImageBytes > maxImageGenerationTotalBytes) {
        throw const AiRequestException(
          'إجمالي حجم الصور كبير جدًا. حاول استخدام صور أقل أو صورًا بحجم أصغر.',
        );
      }

      imageDataUrls.add(_imageDataUrl(image));
    }

    if (imageDataUrls.isNotEmpty) {
      body['imageDataUrls'] = imageDataUrls;
    }

    _addServiceData(
      body,
      serviceTitle: serviceTitle,
      serviceContext: serviceContext,
    );

    final response = await _post(
      imageEndpoint,
      body: body,
      timeout: imageTimeout,
      requestId: requestId,
    );

    final data = _decodeMap(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiRequestException(
        _serverError(response.statusCode, data),
        statusCode: response.statusCode,
      );
    }

    if (data == null) {
      throw const AiRequestException(
        'رد خدمة إنشاء الصور غير مفهوم.',
      );
    }

    if (data['ok'] != true) {
      throw AiRequestException(
        _errorFromData(
          data,
          fallback: 'تعذر إنشاء الصورة حاليًا.',
        ),
        statusCode: response.statusCode,
      );
    }

    final imageDataUrl = data['imageDataUrl']?.toString().trim();
    if (imageDataUrl != null && imageDataUrl.isNotEmpty) {
      return imageDataUrl;
    }

    final imageUrl = data['imageUrl']?.toString().trim();
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return imageUrl;
    }

    throw const AiRequestException('خدمة الصور لم ترجع صورة.');
  }

  static void _addServiceData(
    Map<String, dynamic> body, {
    String? serviceTitle,
    String? serviceContext,
  }) {
    final cleanTitle = serviceTitle?.trim();
    final cleanContext = serviceContext?.trim();

    if (cleanTitle != null && cleanTitle.isNotEmpty) {
      body['serviceTitle'] = cleanTitle;
    }

    if (cleanContext != null && cleanContext.isNotEmpty) {
      body['serviceContext'] = cleanContext;
    }
  }

  static String _readAnswer(http.Response response) {
    final data = _decodeMap(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiRequestException(
        _serverError(response.statusCode, data),
        statusCode: response.statusCode,
      );
    }

    if (data == null) {
      throw AiRequestException(
        'رد خادم الذكاء الاصطناعي غير مفهوم (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (data['ok'] != true) {
      throw AiRequestException(
        _errorFromData(
          data,
          fallback: 'صاحبي مش قادر يرد دلوقتي. جرّب تاني.',
        ),
        statusCode: response.statusCode,
      );
    }

    final answer = data['answer']?.toString().trim();
    if (answer == null || answer.isEmpty) {
      throw AiRequestException(
        'الذكاء الاصطناعي لم يرجع نتيجة (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    return answer;
  }

  static Future<http.Response> _post(
    String endpoint, {
    required Map<String, dynamic> body,
    required Duration timeout,
    String? requestId,
  }) async {
    try {
      final deviceId = await getDeviceId();
      final suppliedRequestId = requestId?.trim();
      final effectiveRequestId =
          suppliedRequestId != null && suppliedRequestId.isNotEmpty
              ? suppliedRequestId
              : _newRequestId();

      return await Sa7biNetworkClient.client
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Cache-Control': 'no-cache',
              'Pragma': 'no-cache',
              deviceIdHeader: deviceId,
              requestIdHeader: effectiveRequestId,
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const AiRequestException(
        'الاتصال بالخادم استغرق وقتًا أطول من اللازم. '
        'قد يكون الخادم استلم الطلب بالفعل؛ لا تعِد طلبًا مدفوعًا بسرعة.',
      );
    } on http.ClientException catch (error) {
      throw AiRequestException(
        'تعذر الاتصال بالخادم: ${error.message}',
      );
    } on FormatException {
      throw const AiRequestException(
        'تعذر تجهيز طلب الذكاء الاصطناعي.',
      );
    } on AiRequestException {
      rethrow;
    } catch (error) {
      throw AiRequestException(_connectionError(error));
    }
  }

  static Map<String, dynamic>? _decodeMap(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static String _errorFromData(
    Map<String, dynamic> data, {
    required String fallback,
  }) {
    final error = data['error']?.toString().trim();
    if (error != null && error.isNotEmpty) {
      return _friendlyError(error);
    }
    return fallback;
  }

  static String _serverError(
    int statusCode,
    Map<String, dynamic>? data,
  ) {
    final serverMessage = data?['error']?.toString().trim();

    if (serverMessage != null && serverMessage.isNotEmpty) {
      return _friendlyError(serverMessage);
    }

    switch (statusCode) {
      case 400:
        return 'الطلب غير صحيح.';
      case 401:
      case 403:
        return 'خدمة الذكاء الاصطناعي تحتاج إعداد صلاحية صحيح.';
      case 408:
        return 'الطلب استغرق وقتًا أطول من اللازم.';
      case 413:
        return 'البيانات المرسلة كبيرة جدًا.';
      case 429:
        return 'الخدمة مشغولة حاليًا. حاول بعد لحظات.';
      case 500:
        return 'حصل خطأ داخل الخادم.';
      case 502:
        return 'خدمة الذكاء الاصطناعي لم ترجع ردًا صحيحًا.';
      case 503:
        return 'الخدمة غير متاحة مؤقتًا.';
      case 504:
        return 'الخدمة استغرقت وقتًا أطول من اللازم.';
      default:
        return 'حصل خطأ في الاتصال بالخادم (HTTP $statusCode).';
    }
  }

  static String _friendlyError(String value) {
    final error = value.trim();

    switch (error) {
      case 'GEMINI_API_KEY_MISSING':
      case 'OPENAI_API_KEY_MISSING':
        return 'خدمة الذكاء الاصطناعي غير مُعدة حاليًا.';
      case 'OPENAI_REQUEST_FAILED':
        return 'خدمة الذكاء الاصطناعي لم تستطع تنفيذ الطلب حاليًا.';
      case 'OPENAI_EMPTY_RESPONSE':
      case 'EMPTY_AI_RESPONSE':
        return 'الذكاء الاصطناعي لم يرجع ردًا. جرّب تاني.';
      case 'EMPTY_MESSAGE':
        return 'لم يتم إرسال رسالة.';
      case 'INVALID_IMAGE':
      case 'INVALID_IMAGES':
        return 'الصورة أو الصور المرسلة غير صالحة أو كبيرة جدًا.';
      case 'BODY_TOO_LARGE':
        return 'البيانات المرسلة كبيرة جدًا.';
      case 'INVALID_JSON':
      case 'INVALID_JSON_BODY':
        return 'البيانات المرسلة غير صحيحة.';
      case 'NOT_FOUND':
        return 'خدمة الذكاء الاصطناعي غير موجودة حاليًا.';
      case 'NO_IMAGE_RESULT':
      case 'EMPTY_IMAGE_RESPONSE':
        return 'خدمة الصور لم ترجع نتيجة.';
      case 'IMAGE_FORMAT_NOT_SUPPORTED':
        return 'صيغة الصورة التي رجعتها الخدمة غير مدعومة.';
      case 'EMPTY_PROMPT':
        return 'اكتب وصف الصورة أولًا.';
      case 'IMAGE_GENERATION_FAILED':
      case 'ALL_IMAGE_PROVIDERS_FAILED':
        return 'تعذر إنشاء الصورة حاليًا.';
      case 'ALL_AI_PROVIDERS_FAILED':
        return 'تعذر تشغيل الذكاء الاصطناعي حاليًا. حاول مرة أخرى.';
      case 'DEVICE_ID_REQUIRED':
        return 'تعذر التعرف على جهازك. اقفل التطبيق وافتحه مرة أخرى.';
      case 'REQUEST_ID_REQUIRED':
        return 'تعذر تجهيز الطلب. حاول مرة أخرى.';
      case 'INSUFFICIENT_CREDITS':
      case 'INSUFFICIENT_QUOTA':
        return 'رصيد الذكاء الاصطناعي خلص. يمكنك الحصول على رصيد إضافي من الإعلانات لاحقًا.';
      case 'CREDITS_REQUIRED':
        return 'لا يوجد رصيد كافٍ لتنفيذ طلب الذكاء الاصطناعي.';
      case 'CREDIT_RESERVATION_FAILED':
        return 'تعذر حجز رصيد الطلب. حاول مرة أخرى.';
      case 'CREDIT_COMMIT_FAILED':
        return 'تم تنفيذ الطلب، لكن تعذر تحديث الرصيد بشكل صحيح.';
      case 'SA7BI_CREDITS_BINDING_MISSING':
        return 'خدمة الرصيد غير متاحة حاليًا.';
      default:
        return error.isEmpty ? 'حصل خطأ غير معروف.' : error;
    }
  }

  static String _connectionError(Object error) {
    final value = error.toString().toLowerCase();

    if (value.contains('timeout') || value.contains('timed out')) {
      return 'الاتصال بالخادم استغرق وقتًا أطول من اللازم.';
    }

    if (value.contains('socket') ||
        value.contains('network') ||
        value.contains('connection')) {
      return 'تأكد من اتصال الإنترنت وحاول مرة أخرى.';
    }

    return 'تعذر الاتصال بخدمة صاحبي حاليًا: $error';
  }
}

class ServerCreditsResult {
  final String deviceId;
  final int balance;
  final int initialCredits;
  final int rewardedAdCredits;
  final int dailyRewardedAds;
  final int dailyRewardedAdsLimit;
  final int? textCost;
  final int? imageAnalysisCost;
  final int? videoAnalysisCost;
  final int? imageGenerationCost;
  final int? imageEditCost;
  final Map<String, dynamic> raw;

  const ServerCreditsResult({
    required this.deviceId,
    required this.balance,
    required this.initialCredits,
    required this.rewardedAdCredits,
    required this.dailyRewardedAds,
    required this.dailyRewardedAdsLimit,
    required this.textCost,
    required this.imageAnalysisCost,
    required this.videoAnalysisCost,
    required this.imageGenerationCost,
    required this.imageEditCost,
    required this.raw,
  });

  factory ServerCreditsResult.fromMap(
    Map<String, dynamic> map, {
    required String deviceId,
  }) {
    final costs = map['costs'] is Map
        ? Map<String, dynamic>.from(map['costs'] as Map)
        : <String, dynamic>{};

    final rewarded = map['rewardedAds'] is Map
        ? Map<String, dynamic>.from(map['rewardedAds'] as Map)
        : <String, dynamic>{};

    return ServerCreditsResult(
      deviceId: deviceId,
      balance: _readInt(
        map['balance'] ?? map['credits'] ?? map['remaining'],
      ),
      initialCredits: _readInt(map['initialCredits']),
      rewardedAdCredits: _readInt(
        map['rewardedAdCredits'] ?? map['reward'],
      ),
      dailyRewardedAds: _readInt(
        rewarded['used'] ?? map['dailyRewardedAds'],
      ),
      dailyRewardedAdsLimit: _readInt(
        rewarded['limit'] ?? map['dailyRewardedAdsLimit'],
      ),
      textCost: _readNullableInt(
        costs['text'] ?? map['textCost'],
      ),
      imageAnalysisCost: _readNullableInt(
        costs['image_analysis'] ?? map['imageAnalysisCost'],
      ),
      videoAnalysisCost: _readNullableInt(
        costs['video_analysis'] ?? map['videoAnalysisCost'],
      ),
      imageGenerationCost: _readNullableInt(
        costs['image_generation'] ?? map['imageGenerationCost'],
      ),
      imageEditCost: _readNullableInt(
        costs['image_edit'] ?? map['imageEditCost'],
      ),
      raw: Map<String, dynamic>.from(map),
    );
  }

  static int _readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int? _readNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();

    return int.tryParse(value.toString());
  }
}

class BackendConnectionResult {
  final bool isAvailable;
  final String? error;
  final String? version;
  final int? statusCode;

  const BackendConnectionResult._({
    required this.isAvailable,
    this.error,
    this.version,
    this.statusCode,
  });

  const BackendConnectionResult.success({
    String? version,
    int? statusCode,
  }) : this._(
          isAvailable: true,
          version: version,
          statusCode: statusCode,
        );

  const BackendConnectionResult.failure(
    String error, {
    int? statusCode,
  }) : this._(
          isAvailable: false,
          error: error,
          statusCode: statusCode,
        );
}

class AiRequestException implements Exception {
  final String message;
  final int? statusCode;

  const AiRequestException(
    this.message, {
    this.statusCode,
  });

  @override
  String toString() => 'AiRequestException: $message';
}
