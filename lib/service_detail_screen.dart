import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'chat_screen.dart';
import 'config/service_keys.dart';
import 'service_config.dart';
import 'services/service_content_service.dart';
import 'widgets/merchant_location_preferences.dart';

class ServiceDetailScreen extends StatefulWidget {
  final Sa7biService service;

  const ServiceDetailScreen({
    super.key,
    required this.service,
  });

  @override
  State<ServiceDetailScreen> createState() =>
      _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  static const Color _background = Color(0xFF070910);
  static const Color _surface = Color(0xFF151923);
  static const Color _gold = Color(0xFFFFD76A);

  List<ServiceContentItem> _items = <ServiceContentItem>[];

  bool _loading = false;
  bool _showingCache = false;
  bool _loadedOnce = false;

  String? _error;

  String get _title {
    if (widget.service.serviceKey == ServiceKeys.merchant) {
      return 'أفضل العروض';
    }

    return widget.service.title;
  }

  bool get _hasLiveSource {
    return ServiceContentService.hasLiveSource(
      widget.service.serviceKey,
    );
  }

  @override
  void initState() {
    super.initState();
    _loadInitialContent();
  }

  Future<void> _loadInitialContent() async {
    final cached = await ServiceContentService.loadCached(
      widget.service.serviceKey,
    );

    if (!mounted) return;

    if (cached.isNotEmpty) {
      setState(() {
        _items = cached;
        _showingCache = true;
        _loadedOnce = true;
      });
    }

    if (_hasLiveSource) {
      await _refreshContent();
    } else {
      if (!mounted) return;

      setState(() {
        _loadedOnce = true;
      });
    }
  }

  Future<void> _refreshContent() async {
    if (!_hasLiveSource || _loading) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final freshItems = await ServiceContentService.fetch(
        widget.service.serviceKey,
      );

      if (!mounted) return;

      if (freshItems.isNotEmpty) {
        await ServiceContentService.saveCached(
          widget.service.serviceKey,
          freshItems,
        );

        if (!mounted) return;

        setState(() {
          _items = freshItems;
          _showingCache = false;
          _error = null;
        });
      } else {
        setState(() {
          if (_items.isEmpty) {
            _error =
                'المصدر متاح لكنه لم يرجع محتوى يمكن عرضه الآن.';
          } else {
            _showingCache = true;
            _error =
                'لم يصل محتوى أحدث. ما زالت آخر بيانات محفوظة ظاهرة.';
          }
        });
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        if (_items.isEmpty) {
          _error = _friendlyError(error);
        } else {
          _showingCache = true;
          _error =
              'تعذر التحديث الآن. نعرض آخر محتوى محفوظ على الجهاز.';
        }
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadedOnce = true;
        });
      }
    }
  }

  String _friendlyError(Object error) {
    final message = error.toString();

    if (message.contains('NO_RECENT_NEWS_AVAILABLE')) {
      return 'لا توجد أخبار حديثة مؤرخة من المصدر حاليًا.';
    }

    if (message.contains('SocketException') ||
        message.contains('ClientException') ||
        message.contains('TimeoutException')) {
      return 'الاتصال ضعيف أو المصدر لم يستجب. حاول التحديث بعد قليل.';
    }

    return 'تعذر تحميل المحتوى من المصدر حاليًا.';
  }

  List<String> get _topics {
    switch (widget.service.serviceKey) {
      case ServiceKeys.kitchen:
        return [
          'وصفات وأفكار وجبات',
          'المكونات والمقادير وبدائلها',
          'طرق الطبخ وحفظ الطعام',
          'تخطيط الوجبات وقوائم المشتريات',
        ];

      case ServiceKeys.merchant:
        return [
          'عروض الملابس والأحذية',
          'خصومات المطاعم والكافيهات',
          'عروض السوبر ماركت',
          'الإلكترونيات والأدوات المنزلية',
          'مقارنة الأسعار حسب المنطقة',
        ];

      case ServiceKeys.pharmacy:
        return [
          'معلومات دوائية توعوية',
          'الاستخدام الآمن للأدوية',
          'قراءة النشرات الدوائية',
          'التحذيرات والتداخلات الدوائية',
        ];

      case ServiceKeys.tradesperson:
        return [
          'صيانة المنزل',
          'مشكلات الكهرباء والسباكة',
          'صيانة الأجهزة والأثاث',
          'متى تحتاج إلى فني متخصص؟',
        ];

      case ServiceKeys.worship:
        return [
          'القرآن الكريم وفهرس السور والقراء',
          'الأحاديث مع ذكر المصدر',
          'التفسير والمواد الصوتية',
          'الأذكار والمعلومات الدينية',
        ];

      case ServiceKeys.shopping:
        return [
          'مقارنة المنتجات والمواصفات',
          'اختيار المنتج حسب الميزانية',
          'نصائح الشراء الذكي',
          'متابعة الأسعار والعروض الموثقة',
        ];

      case ServiceKeys.hobbiesSports:
        return [
          'أفكار الهوايات والأنشطة',
          'الرياضة واللياقة',
          'الألعاب والأنشطة الجماعية',
          'تطوير المهارات',
        ];

      case ServiceKeys.sportsNews:
        return [
          'أخبار الرياضة الحديثة',
          'المباريات والبطولات',
          'النتائج والتحليلات',
          'أخبار الفرق واللاعبين',
        ];

      case ServiceKeys.entertainment:
        return [
          'أخبار الفن والسينما',
          'الأفلام والمسلسلات',
          'الثقافة والفعاليات',
          'المحتوى الترفيهي',
        ];

      case ServiceKeys.technology:
        return [
          'أخبار التكنولوجيا',
          'الذكاء الاصطناعي',
          'الأجهزة والتطبيقات',
          'الابتكارات والبرمجة',
        ];

      case ServiceKeys.podcasts:
        return [
          'برامج البودكاست',
          'الحلقات المنشورة حديثًا',
          'مصادر الاستماع الرسمية',
          'موضوعات الحلقات',
        ];

      case ServiceKeys.education:
        return [
          'شرح الدروس والمفاهيم',
          'تعلم اللغات',
          'التدريبات والأسئلة',
          'خطط المذاكرة',
        ];

      case ServiceKeys.career:
        return [
          'فرص العمل',
          'المهارات المطلوبة',
          'كتابة السيرة الذاتية',
          'الاستعداد لمقابلات العمل',
        ];

      default:
        return [
          widget.service.description,
          'مساعدة وإرشادات حسب احتياجك',
        ];
    }
  }

  String get _intro {
    if (widget.service.serviceKey == ServiceKeys.merchant) {
      return 'حدد احتياجك ومنطقتك للبحث عن العروض. لن نعرض سعرًا أو خصمًا على أنه حقيقي أو حالي إلا بعد ربطه بمصدر واضح.';
    }

    if (widget.service.serviceKey == ServiceKeys.worship) {
      return 'مصادر القرآن والحديث والتفسير تُحمّل من الخدمات المتاحة. راجع المصدر قبل اعتماد أي نص أو حكم ديني.';
    }

    return widget.service.description;
  }

  Future<void> _openSource(
    ServiceContentItem item,
  ) async {
    final value = item.sourceUrl.trim();

    if (value.isEmpty) return;

    final uri = Uri.tryParse(value);

    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return;
    }

    try {
      await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر فتح الرابط حاليًا.'),
        ),
      );
    }
  }

  void _openChat({
    ServiceContentItem? item,
    String? topic,
  }) {
    final contextParts = <String>[
      widget.service.aiRole,
      'القسم الحالي: $_title.',
    ];

    if (topic != null && topic.trim().isNotEmpty) {
      contextParts.add(
        'الموضوع الذي اختاره المستخدم: ${topic.trim()}. '
        'ابدأ بمساعدة عملية ومباشرة مرتبطة بهذا الموضوع، '
        'واطلب توضيحًا واحدًا فقط إذا كانت هناك معلومة أساسية ناقصة.',
      );

      if (!_hasLiveSource) {
        contextParts.add(
          'لا يوجد حاليًا مصدر بيانات مباشر موصول لهذا القسم. '
          'قدّم شرحًا وإرشادات عامة فقط، ولا تعرض أخبارًا أو أسعارًا '
          'أو عروضًا أو فرصًا حالية على أنها مؤكدة. '
          'إذا طلب المستخدم معلومة حديثة، وضّح حاجتك إلى مصدر موثوق أو رابط للتحقق.',
        );
      }
    }

    if (widget.service.serviceKey == ServiceKeys.merchant) {
      contextParts.add(
        'لا توجد قاعدة عروض وأسعار محلية موثقة موصولة حاليًا. '
        'لا تخترع متجرًا أو خصمًا أو سعرًا أو توافر منتج. '
        'ساعد المستخدم في تحديد احتياجه ومقارنة المواصفات، '
        'واطلب رابط العرض للتحقق منه.',
      );
    }

    if (item != null) {
      contextParts.add(
        'المحتوى الذي اختاره المستخدم:\n'
        'العنوان: ${item.title}\n'
        'المصدر: ${item.source}\n'
        'تاريخ النشر: ${item.publishedAt.isEmpty ? 'غير متاح' : item.publishedAt}\n'
        'التفاصيل: ${item.description}\n'
        'رابط المصدر: ${item.sourceUrl}',
      );
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          serviceKey: widget.service.serviceKey,
          serviceTitle: _title,
          serviceContext: contextParts.join('\n\n'),
        ),
      ),
    );
  }

  String _formatDate(String value) {
    final date = ServiceContentService.parseDate(value);

    if (date == null) {
      return 'غير متاح';
    }

    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');

    return '$day/$month/${local.year}';
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            widget.service.color.withValues(alpha: 0.22),
            _surface,
            const Color(0xFF0C1018),
          ],
        ),
        border: Border.all(
          color: widget.service.color.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.service.color.withValues(alpha: 0.13),
                  border: Border.all(
                    color: widget.service.color.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  widget.service.icon,
                  color: widget.service.color,
                  size: 32,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  _title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            _intro,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopics() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ماذا ستجد في هذا القسم؟',
          style: TextStyle(
            color: _gold,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 12),
        ..._topics.map(
          (topic) => Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _openChat(topic: topic),
              borderRadius: BorderRadius.circular(15),
              splashColor: widget.service.color.withValues(alpha: 0.12),
              highlightColor: widget.service.color.withValues(alpha: 0.06),
              child: Container(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: widget.service.color,
                      size: 21,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        topic,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white.withValues(alpha: 0.55),
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotice({
    required IconData icon,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF202532),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _gold, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContentCard(ServiceContentItem item) {
    final hasDate = item.publishedAt.trim().isNotEmpty;
    final hasLink = item.sourceUrl.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              height: 1.5,
            ),
          ),
          if (item.description.trim().isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(
              item.description,
              maxLines: 7,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.7,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _metadataChip(
                Icons.source_outlined,
                item.source.isEmpty ? 'المصدر غير محدد' : item.source,
              ),
              if (hasDate)
                _metadataChip(
                  Icons.calendar_today_outlined,
                  'النشر: ${_formatDate(item.publishedAt)}',
                ),
              if (!hasDate)
                _metadataChip(
                  Icons.update_rounded,
                  'تاريخ النشر غير متاح',
                ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              if (hasLink)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openSource(item),
                    icon: const Icon(Icons.open_in_new_rounded, size: 17),
                    label: const Text('فتح المصدر'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _gold,
                      side: BorderSide(
                        color: _gold.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
              if (hasLink) const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _openChat(item: item),
                  icon: const Icon(Icons.chat_bubble_outline, size: 17),
                  label: const Text('اسأل صاحبي'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _gold,
                    foregroundColor: const Color(0xFF171717),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metadataChip(
    IconData icon,
    String label,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: _gold,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveContent() {
    if (!_hasLiveSource) {
      return _buildNotice(
        icon: Icons.info_outline_rounded,
        text:
            'مصدر المحتوى المباشر لهذا القسم لم يتم ربطه بعد. '
            'الموضوعات الموجودة بالأعلى توضح نطاق الخدمة فقط، '
            'وليست أخبارًا أو عروضًا حية.',
      );
    }

    if (_loading && _items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: CircularProgressIndicator(
            color: _gold,
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return _buildNotice(
        icon: Icons.cloud_off_outlined,
        text: _error ??
            'لا يوجد محتوى حديث قابل للعرض من المصدر الآن.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'المحتوى من المصادر',
                style: TextStyle(
                  color: _gold,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (_showingCache)
              const Text(
                'نسخة محفوظة',
                style: TextStyle(
                  color: Colors.orangeAccent,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_error != null) ...[
          _buildNotice(
            icon: Icons.info_outline,
            text: _error!,
          ),
          const SizedBox(height: 10),
        ],
        ..._items.map(_buildContentCard),
      ],
    );
  }

  Widget _buildMerchantNotice() {
    if (widget.service.serviceKey != ServiceKeys.merchant) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        const MerchantLocationPreferences(),
        const SizedBox(height: 10),
        _buildNotice(
          icon: Icons.verified_outlined,
          text:
              'لا توجد حاليًا قاعدة بيانات عروض وأسعار محلية موصولة. '
              'لن نعرض سعرًا أو خصمًا غير متحقق. اختيار المنطقة يُحفظ '
              'فقط، ولا يعني توفر عروض في منطقتك حتى يتم ربط مصدر موثوق.',
        ),
      ],
    );
  }

  Widget _buildSafetyNotice() {
    if (widget.service.serviceKey == ServiceKeys.pharmacy) {
      return _buildNotice(
        icon: Icons.health_and_safety_outlined,
        text:
            'المعلومات الدوائية يجب أن تكون للتوعية العامة فقط. '
            'لا تبدأ أو توقف دواءً ولا تغيّر جرعته دون الرجوع للطبيب أو الصيدلي.',
      );
    }

    if (widget.service.serviceKey == ServiceKeys.worship) {
      return _buildNotice(
        icon: Icons.menu_book_outlined,
        text:
            'راجع مصدر الآيات والأحاديث والتفسير قبل اعتماد النص أو نشره. '
            'المحتوى الصوتي لا يعني وجود نص تفسير مكتوب.',
      );
    }

    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0C1018),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          _title,
          textDirection: TextDirection.rtl,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          if (_hasLiveSource)
            IconButton(
              tooltip: 'تحديث المحتوى',
              onPressed: _loading ? null : _refreshContent,
              icon: _loading
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _gold,
                      ),
                    )
                  : const Icon(
                      Icons.refresh_rounded,
                      color: _gold,
                    ),
            ),
        ],
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: RefreshIndicator(
          color: _gold,
          backgroundColor: _surface,
          onRefresh: _refreshContent,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              _buildHeader(),
              const SizedBox(height: 22),
              _buildTopics(),
              const SizedBox(height: 14),
              _buildMerchantNotice(),
              _buildSafetyNotice(),
              const SizedBox(height: 22),
              _buildLiveContent(),
              if (!_loadedOnce && _hasLiveSource)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: _gold,
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              SizedBox(
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: () => _openChat(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _gold,
                    foregroundColor: const Color(0xFF171717),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(
                    Icons.chat_bubble_outline_rounded,
                  ),
                  label: const Text(
                    'ابدأ مع صاحبي',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
