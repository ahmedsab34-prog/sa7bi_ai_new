
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme/sa7bi_theme.dart';

class OwnerProfileScreen extends StatelessWidget {
  const OwnerProfileScreen({super.key});

  static const String founderArabicName = 'أحمد سليمان حسين صبرة';
  static const String founderEnglishName =
      'Ahmad Suleiman Hussein Sabra';

  static const String arabicBio =
      'أحمد سليمان حسين صبرة، مؤسس ومطوّر مشروع صاحبي AI. '
      'أعمل على بناء تجربة عربية ذكية تجمع أدوات الذكاء الاصطناعي '
      'والمحادثة والإبداع والمحتوى الرقمي في مكان واحد، بهدف جعل '
      'التكنولوجيا أقرب وأسهل وأكثر فائدة للجميع.';

  static const String englishBio =
      'Ahmad Suleiman Hussein Sabra is the Founder and Developer '
      'of Sa7bi AI, building an Arabic-first AI experience that '
      'brings intelligent assistance, conversation, creativity, '
      'and useful digital content together in one accessible place.';

  static const String founderImage =
      'file_00000000b58881f4b9d70abfa1298442.png';

  static const String heroImage =
      'assets/3d/hero_identity/stickers/hero_full_identity.png';

  @override
  Widget build(BuildContext context) {
    final year = DateTime.now().year;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Sa7biTheme.background,
        appBar: AppBar(
          title: const Text('عن صاحبي AI'),
          backgroundColor: Sa7biTheme.background,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildIdentityCard(),
                const SizedBox(height: 16),
                _buildBioCard(
                  title: 'نبذة عن المؤسس والمطوّر',
                  text: arabicBio,
                  icon: Icons.person_rounded,
                  direction: TextDirection.rtl,
                ),
                const SizedBox(height: 12),
                _buildBioCard(
                  title: 'Founder & Developer',
                  text: englishBio,
                  icon: Icons.public_rounded,
                  direction: TextDirection.ltr,
                ),
                const SizedBox(height: 12),
                _buildSocialLinksCard(context),
                const SizedBox(height: 12),
                _buildMissionCard(),
                const SizedBox(height: 12),
                _buildCopyrightCard(year),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIdentityCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color(0xFF1A3154),
            Color(0xFF101B31),
            Color(0xFF160F22),
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: Sa7biTheme.cyan.withValues(alpha: 0.42),
        ),
        boxShadow: [
          BoxShadow(
            color: Sa7biTheme.blue.withValues(alpha: 0.18),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildPortrait(
                image: founderImage,
                label: 'المؤسس',
                isFounder: true,
              ),
              const SizedBox(width: 22),
              _buildPortrait(
                image: heroImage,
                label: 'شخصية المشروع السابقة',
                isFounder: false,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Sa7biTheme.navyDeep,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Sa7biTheme.cyan.withValues(alpha: 0.42),
                  ),
                ),
                child: Image.asset(
                  'app_icon.png',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(
                      Icons.auto_awesome_rounded,
                      color: Sa7biTheme.cyan,
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'صاحبي AI',
                style: TextStyle(
                  color: Sa7biTheme.textPrimary,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'SA7BI AI',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: Sa7biTheme.cyan,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  Sa7biTheme.cyan.withValues(alpha: 0.85),
                  Sa7biTheme.wine.withValues(alpha: 0.75),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            founderArabicName,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Sa7biTheme.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            founderEnglishName,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Sa7biTheme.textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: Sa7biTheme.cyan.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: Sa7biTheme.cyan.withValues(alpha: 0.32),
              ),
            ),
            child: const Text(
              'مؤسس ومطوّر المشروع',
              style: TextStyle(
                color: Sa7biTheme.cyan,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortrait({
    required String image,
    required String label,
    required bool isFounder,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 112,
          height: 112,
          padding: EdgeInsets.all(isFounder ? 3 : 5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: isFounder ? Sa7biTheme.brandGradient : null,
            color: isFounder ? null : Sa7biTheme.navyDeep,
            border: isFounder
                ? null
                : Border.all(
                    color: Sa7biTheme.wine.withValues(alpha: 0.75),
                    width: 1.5,
                  ),
            boxShadow: [
              BoxShadow(
                color: (isFounder
                        ? Sa7biTheme.cyan
                        : Sa7biTheme.wine)
                    .withValues(alpha: 0.22),
                blurRadius: 17,
                spreadRadius: 1,
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              image,
              fit: isFounder ? BoxFit.cover : BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return const ColoredBox(
                  color: Sa7biTheme.navyDeep,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: Sa7biTheme.cyan,
                    size: 48,
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isFounder
                ? Sa7biTheme.textPrimary
                : Sa7biTheme.textSecondary,
            fontSize: isFounder ? 12 : 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildBioCard({
    required String title,
    required String text,
    required IconData icon,
    required TextDirection direction,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Sa7biTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Sa7biTheme.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: Sa7biTheme.brandGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: Sa7biTheme.background,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  textDirection: direction,
                  style: const TextStyle(
                    color: Sa7biTheme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            text,
            textDirection: direction,
            textAlign: TextAlign.start,
            style: const TextStyle(
              color: Sa7biTheme.textSecondary,
              fontSize: 13,
              height: 1.85,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSocialLink(
    BuildContext context,
    String url,
  ) async {
    final uri = Uri.tryParse(url);

    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      _showSocialLinkError(context);
      return;
    }

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened && context.mounted) {
        _showSocialLinkError(context);
      }
    } catch (_) {
      if (context.mounted) {
        _showSocialLinkError(context);
      }
    }
  }

  void _showSocialLinkError(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('تعذر فتح الرابط. حاول مرة أخرى.'),
        ),
      );
  }

  Widget _buildSocialLinksCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Sa7biTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Sa7biTheme.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(
                Icons.connect_without_contact_rounded,
                color: Sa7biTheme.cyan,
                size: 22,
              ),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'تابع القنوات الرسمية',
                  style: TextStyle(
                    color: Sa7biTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'تابع أخبار ومحتوى صاحبي AI من القنوات الرسمية للمؤسس.',
            textDirection: TextDirection.rtl,
            style: TextStyle(
              color: Sa7biTheme.textSecondary,
              fontSize: 12,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              _buildSocialLink(
                context: context,
                title: 'Facebook',
                handle: '@ahmedsab34',
                icon: Icons.facebook_rounded,
                color: const Color(0xFF1877F2),
                url: 'https://www.facebook.com/ahmedsab34',
              ),
              _buildSocialLink(
                context: context,
                title: 'Telegram',
                handle: '@ahmed_sab34',
                icon: Icons.send_rounded,
                color: const Color(0xFF2AABEE),
                url: 'https://t.me/ahmed_sab34',
              ),
              _buildSocialLink(
                context: context,
                title: 'Instagram',
                handle: '@ahmedsab34',
                icon: Icons.camera_alt_rounded,
                color: const Color(0xFFE66AA6),
                url: 'https://www.instagram.com/ahmedsab34/',
              ),
              _buildSocialLink(
                context: context,
                title: 'TikTok',
                handle: '@ahmedsab344',
                icon: Icons.music_note_rounded,
                color: Sa7biTheme.textPrimary,
                url: 'https://www.tiktok.com/@ahmedsab344',
              ),
              _buildSocialLink(
                context: context,
                title: 'YouTube',
                handle: '@ahmedsab3440',
                icon: Icons.play_circle_fill,
                color: const Color(0xFFFF4545),
                url: 'https://www.youtube.com/@ahmedsab3440',
              ),
            ],
          ),
          const SizedBox(height: 11),
          const Text(
            'تفتح الروابط القنوات خارج التطبيق. لا نطلب كلمات مرور أو صلاحيات دخول.',
            textDirection: TextDirection.rtl,
            style: TextStyle(
              color: Sa7biTheme.textMuted,
              fontSize: 10,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSocialLink({
    required BuildContext context,
    required String title,
    required String handle,
    required IconData icon,
    required Color color,
    required String url,
  }) {
    return Material(
      color: Sa7biTheme.backgroundRaised,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => _openSocialLink(context, url),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minWidth: 126),
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Sa7biTheme.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      color: Sa7biTheme.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    handle,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      color: Sa7biTheme.textSecondary,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 5),
              const Icon(
                Icons.open_in_new_rounded,
                color: Sa7biTheme.textMuted,
                size: 13,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMissionCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: Sa7biTheme.darkGlassGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Sa7biTheme.borderWine),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: Sa7biTheme.cyan,
              ),
              SizedBox(width: 9),
              Text(
                'رؤيتنا',
                style: TextStyle(
                  color: Sa7biTheme.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          Text(
            'تقديم مساعد عربي عملي يجمع الذكاء الاصطناعي والتعلم والإبداع '
            'والمحتوى المفيد، مع الاهتمام بسهولة الاستخدام والخصوصية '
            'وإمكانية الوصول.',
            style: TextStyle(
              color: Sa7biTheme.textSecondary,
              fontSize: 13,
              height: 1.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCopyrightCard(int year) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Sa7biTheme.backgroundRaised,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Sa7biTheme.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.verified_user_outlined,
            color: Sa7biTheme.cyan,
            size: 23,
          ),
          const SizedBox(height: 9),
          const Text(
            'حقوق المشروع والملكية الفكرية',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Sa7biTheme.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '© $year Ahmad Suleiman Hussein Sabra — Sa7bi AI. '
            'All Rights Reserved.',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Sa7biTheme.textSecondary,
              fontSize: 10,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'بيان تعريفي داخل التطبيق، ولا يُعد وحده شهادة تسجيل '
            'أو إثباتًا رسميًا لتسجيل العلامة التجارية.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Sa7biTheme.textMuted,
              fontSize: 10,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}
