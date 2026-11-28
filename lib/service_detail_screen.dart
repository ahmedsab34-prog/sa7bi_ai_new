
import 'package:flutter/material.dart';

import 'chat_screen.dart';
import 'config/service_keys.dart';
import 'service_config.dart';

class ServiceDetailScreen extends StatelessWidget {
  final Sa7biService service;

  const ServiceDetailScreen({
    super.key,
    required this.service,
  });

  static const Color _background = Color(0xFF070910);
  static const Color _surface = Color(0xFF151923);
  static const Color _gold = Color(0xFFFFD76A);

  String get _title {
    if (service.serviceKey == ServiceKeys.merchant) {
      return 'أفضل العروض';
    }
    return service.title;
  }

  List<String> get _topics {
    switch (service.serviceKey) {
      case ServiceKeys.kitchen:
        return [
          'وصفات وأفكار وجبات جديدة',
          'مكونات وبدائل متاحة',
          'نصائح الطبخ وحفظ الطعام',
          'تخطيط الوجبات وقوائم المشتريات',
        ];

      case ServiceKeys.merchant:
        return [
          'عروض الملابس والأحذية',
          'خصومات المطاعم والكافيهات',
          'عروض السوبر ماركت والمواد الغذائية',
          'الإلكترونيات والأدوات المنزلية',
          'مقارنة الأسعار والعروض القريبة',
        ];

      case ServiceKeys.pharmacy:
        return [
          'معلومات عامة عن الأدوية',
          'التوعية بالاستخدام الآمن',
          'معلومات الأعشاب والتحذيرات',
          'فهم النشرات والعبوات الدوائية',
        ];

      case ServiceKeys.tradesperson:
        return [
          'إرشادات صيانة المنزل',
          'مشكلات الكهرباء والسباكة',
          'صيانة الأجهزة والأثاث',
          'خطوات الإصلاح الآمن ومتى تحتاج فنيًا',
        ];

      case ServiceKeys.worship:
        return [
          'القرآن الكريم والتفسير',
          'الأذكار والأدعية',
          'الأحاديث مع ذكر المصدر',
          'معلومات إسلامية موثوقة',
        ];

      case ServiceKeys.shopping:
        return [
          'مقارنة المنتجات والمواصفات',
          'اختيار المنتج حسب الميزانية',
          'نصائح الشراء الذكي',
          'قوائم التسوق والاحتياجات',
        ];

      case ServiceKeys.hobbiesSports:
        return [
          'أفكار الهوايات والأنشطة',
          'الرياضة واللياقة',
          'الألعاب والأنشطة الترفيهية',
          'تطوير المهارات والهوايات',
        ];

      case ServiceKeys.sportsNews:
        return [
          'أخبار الرياضة',
          'المباريات والبطولات',
          'النتائج والتحليلات',
          'أخبار الفرق واللاعبين',
        ];

      case ServiceKeys.entertainment:
        return [
          'أخبار الفن والسينما',
          'الأفلام والمسلسلات',
          'الثقافة والفعاليات',
          'الموسيقى والمنوعات',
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
          'اقتراحات البودكاست',
          'أفكار الحلقات والعناوين',
          'إعداد الأسئلة والمقدمات',
          'تلخيص المحتوى الصوتي',
        ];

      case ServiceKeys.education:
        return [
          'شرح الدروس والمفاهيم',
          'تعلم اللغات',
          'التدريبات والأسئلة',
          'خطط المذاكرة وتنظيم التعلم',
        ];

      case ServiceKeys.career:
        return [
          'فرص العمل والمهارات المطلوبة',
          'كتابة السيرة الذاتية',
          'الاستعداد لمقابلات العمل',
          'التطوير المهني والتقديم للوظائف',
        ];

      default:
        return [
          service.description,
          'مساعدة وإرشادات حسب احتياجك',
          'اسأل صاحبي عن أي موضوع متعلق بالقسم',
        ];
    }
  }

  String get _intro {
    if (service.serviceKey == ServiceKeys.merchant) {
      return 'اكتشف أنواع العروض التي تهمك، وحدد منطقتك يدويًا للبحث عن التخفيضات القريبة. لا تظهر الأسعار أو الخصومات على أنها مؤكدة إلا عند توفر مصدر واضح وتاريخ نشر.';
    }

    return service.description;
  }

  void _openChat(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          serviceKey: service.serviceKey,
          serviceTitle: _title,
          serviceContext: service.aiRole,
        ),
      ),
    );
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
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    service.color.withValues(alpha: 0.22),
                    _surface,
                    const Color(0xFF0C1018),
                  ],
                ),
                border: Border.all(
                  color: service.color.withValues(alpha: 0.35),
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
                          color: service.color.withValues(alpha: 0.13),
                          border: Border.all(
                            color: service.color.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Icon(
                          service.icon,
                          color: service.color,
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
            ),
            const SizedBox(height: 22),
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
              (topic) => Container(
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
                      Icons.check_circle_outline_rounded,
                      color: service.color,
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
                  ],
                ),
              ),
            ),
            if (service.serviceKey == ServiceKeys.merchant) ...[
              const SizedBox(height: 12),
              _notice(
                icon: Icons.location_on_outlined,
                text:
                    'اختيار المنطقة يدويًا هو الأساس في هذه المرحلة. لا نعتمد على GPS ولا نعرض عروضًا محلية غير متحققة.',
              ),
              const SizedBox(height: 8),
              _notice(
                icon: Icons.verified_outlined,
                text:
                    'هذه الصفحة تعرض مجالات العروض المستهدفة، وليست دليلًا على وجود عروض حية متصلة حاليًا.',
              ),
            ],
            if (service.serviceKey == ServiceKeys.pharmacy) ...[
              const SizedBox(height: 12),
              _notice(
                icon: Icons.health_and_safety_outlined,
                text:
                    'المعلومات للتوعية العامة ولا تستبدل الطبيب أو الصيدلي. لا تبدأ أو توقف دواءً اعتمادًا على التطبيق وحده.',
              ),
            ],
            if (service.serviceKey == ServiceKeys.worship) ...[
              const SizedBox(height: 12),
              _notice(
                icon: Icons.menu_book_outlined,
                text:
                    'يجب التحقق من مصدر الآيات والأحاديث والأحكام قبل اعتمادها أو نشرها.',
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: () => _openChat(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: const Color(0xFF171717),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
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
    );
  }

  Widget _notice({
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
}
