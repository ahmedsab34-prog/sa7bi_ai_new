import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'ai_service.dart';
import 'audio_center_screen.dart';
import 'interactive_experiences_screen.dart';
import 'khalasana_portal_screen.dart';
import 'social_connect_hub_screen.dart';
import 'app_diagnostics_screen.dart';
import 'monetization_config.dart';
import 'owner_profile_screen.dart';
import 'reminder_settings_screen.dart';
import 'service_config.dart';
import 'services/profile_service.dart';
import 'services/reminder_service.dart';
import 'settings_screen.dart';
import 'theme/sa7bi_theme.dart';
import 'widgets/app_header.dart';
import 'widgets/credits_status.dart';
import 'widgets/profile_bio_status.dart';
import 'widgets/profile_header.dart';
import 'widgets/rewarded_ad_button.dart';

/// لوحة الحساب الرئيسية.
class ProfileScreen extends StatefulWidget {
  final VoidCallback? onProfileTap;
  final VoidCallback? onAudio;

  const ProfileScreen({
    super.key,
    this.onProfileTap,
    this.onAudio,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ProfileService _profileService = ProfileService.instance;
  final ReminderService _reminderService = ReminderService.instance;

  Uint8List? _photo;
  String _displayName = ProfileService.defaultProfileName;
  String _reelName = '';
  String _bio = '';
  String _status = '';

  bool _aiConnected = false;
  bool _loading = true;
  bool _checkingAi = false;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _profileService.changes.addListener(_syncProfile);
    _reminderService.reminders.addListener(_onRemindersChanged);
    _initialize();
  }

  @override
  void dispose() {
    _profileService.changes.removeListener(_syncProfile);
    _reminderService.reminders.removeListener(_onRemindersChanged);
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      await _profileService.initialize();

      if (!mounted) return;

      _syncProfile();

      setState(() {
        _loading = false;
      });

      await _checkAiConnection();
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });
    }
  }

  void _syncProfile() {
    if (!mounted) return;

    setState(() {
      _photo = _profileService.photoBytes;
      _displayName = _profileService.displayName;
      _reelName = _profileService.reelName;
      _bio = _profileService.bio;
      _status = _profileService.status;
      _aiConnected = _profileService.aiConnected;
    });
  }

  void _onRemindersChanged() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _checkAiConnection() async {
    if (_checkingAi) return;

    if (mounted) {
      setState(() {
        _checkingAi = true;
      });
    }

    try {
      final connected = await AiService.checkConnection();
      await _profileService.saveAiConnection(connected);

      if (!mounted) return;

      setState(() {
        _aiConnected = connected;
        _checkingAi = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _aiConnected = false;
        _checkingAi = false;
      });

      try {
        await _profileService.saveAiConnection(false);
      } catch (_) {
        // فشل حفظ الحالة لا يغلق الصفحة.
      }
    }
  }

  Future<void> _refreshProfile() async {
    if (_refreshing) return;

    setState(() {
      _refreshing = true;
    });

    try {
      await _profileService.refresh();

      if (!mounted) return;

      _syncProfile();
      await _checkAiConnection();
    } catch (_) {
      if (!mounted) return;
      _showMessage('تعذر تحديث بيانات الحساب حاليًا.');
    } finally {
      if (mounted) {
        setState(() {
          _refreshing = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted || message.trim().isEmpty) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            textDirection: TextDirection.rtl,
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _openProfileEditor() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.84,
          minChildSize: 0.55,
          maxChildSize: 0.96,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Sa7biTheme.background,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
                border: Border(
                  top: BorderSide(color: Sa7biTheme.border),
                  left: BorderSide(color: Sa7biTheme.border),
                  right: BorderSide(color: Sa7biTheme.border),
                ),
              ),
              child: SafeArea(
                top: false,
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 24),
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Sa7biTheme.textSecondary
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'تعديل الملف الشخصي',
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Sa7biTheme.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ProfileHeader(
                      photo: _photo,
                      displayName: _displayName,
                      reelName: _reelName,
                      onChanged: _syncProfile,
                      onMessage: _showMessage,
                    ),
                    ProfileBioStatus(
                      bio: _bio,
                      status: _status,
                      onProfileChanged: _syncProfile,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildIdentityCard() {
    final hasPhoto = _photo != null && _photo!.isNotEmpty;

    final secondaryText = _status.trim().isNotEmpty
        ? _status.trim()
        : (_bio.trim().isNotEmpty
            ? _bio.trim()
            : 'أضف نبذة وحالة تعبر عنك');

    return Material(
      color: Sa7biTheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: _openProfileEditor,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Sa7biTheme.gold.withValues(alpha: 0.28),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: Sa7biTheme.goldGradient,
                ),
                child: ClipOval(
                  child: ColoredBox(
                    color: Sa7biTheme.background,
                    child: hasPhoto
                        ? Image.memory(
                            _photo!,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) {
                              return const Icon(
                                Icons.person_rounded,
                                color: Sa7biTheme.gold,
                                size: 29,
                              );
                            },
                          )
                        : const Icon(
                            Icons.person_rounded,
                            color: Sa7biTheme.gold,
                            size: 29,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _displayName,
                      textDirection: TextDirection.rtl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Sa7biTheme.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      secondaryText,
                      textDirection: TextDirection.rtl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Sa7biTheme.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.edit_rounded,
                color: Sa7biTheme.gold,
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAiStatusBar() {
    final statusColor =
        _aiConnected ? Sa7biTheme.success : Sa7biTheme.gold;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: Sa7biTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        children: [
          if (_checkingAi || _refreshing)
            SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(
                strokeWidth: 1.7,
                color: statusColor,
              ),
            )
          else
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: statusColor,
                boxShadow: [
                  BoxShadow(
                    color: statusColor.withValues(alpha: 0.3),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _aiConnected
                  ? 'صاحبي AI متصل وجاهز'
                  : 'الاتصال غير مؤكد — افحص الشبكة',
              textDirection: TextDirection.rtl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Sa7biTheme.textPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Icon(
            _aiConnected
                ? Icons.cloud_done_rounded
                : Icons.cloud_off_rounded,
            size: 17,
            color: statusColor,
          ),
          IconButton(
            onPressed: _refreshing ? null : _refreshProfile,
            tooltip: 'تحديث الحساب والاتصال',
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(
              minWidth: 34,
              minHeight: 32,
            ),
            icon: Icon(
              Icons.refresh_rounded,
              size: 18,
              color: statusColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreditsSection() {
    return Row(
      children: [
        const Expanded(
          child: CreditsStatus(
            compact: true,
            showRewardButton: false,
          ),
        ),
        const SizedBox(width: 7),
        const RewardedAdButton(compact: true),
      ],
    );
  }

  // اختصارات الصفحة الشخصية.
  void _openConnect() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const SocialConnectHubScreen(),
      ),
    );
  }

  void _openGames() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const InteractiveExperiencesScreen(),
      ),
    );
  }

  void _openAudioCenter() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const AudioCenterScreen(),
      ),
    );
  }

  void _openKhalasana() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const KhalasanaPortalScreen(),
      ),
    );
  }

  List<_ProfileAction> _buildActions() {
    return [
      _ProfileAction(
        icon: Icons.notifications_active_outlined,
        title: 'التذكيرات',
        subtitle: _reminderService.items.isEmpty
            ? 'الإشعارات والمواعيد'
            : '${_reminderService.items.length} تذكير محفوظ',
        onTap: _openReminders,
      ),
      _ProfileAction(
        icon: Icons.settings_rounded,
        title: 'الإعدادات',
        subtitle: 'التحكم والخصوصية',
        onTap: _openSettings,
      ),
      _ProfileAction(
        icon: Icons.workspace_premium_rounded,
        title: 'المؤسس والمطوّر',
        subtitle: 'صفحة مؤسس مشروع صاحبي AI',
        onTap: _openOwnerProfile,
      ),
      _ProfileAction(
        icon: Icons.fact_check_outlined,
        title: 'تشخيص التطبيق',
        subtitle: 'فحص الشبكة والخدمات',
        onTap: _openDiagnostics,
      ),
      _ProfileAction(
        icon: Icons.share_rounded,
        title: 'مشاركة التطبيق',
        subtitle: 'أرسل رابط صاحبي AI',
        onTap: _shareApp,
      ),
      _ProfileAction(
        icon: Icons.forum_rounded,
        title: 'صاحبي Connect',
        subtitle: 'الشات الخاص والعام والمجموعات',
        onTap: _openConnect,
      ),
      _ProfileAction(
        icon: Icons.sports_esports_rounded,
        title: 'الألعاب',
        subtitle: 'ألعاب فردية وجماعية',
        onTap: _openGames,
      ),
      _ProfileAction(
        icon: Icons.headphones_rounded,
        title: 'مركز الصوت',
        subtitle: 'القرآن والحديث والراديو',
        onTap: _openAudioCenter,
      ),
      _ProfileAction(
        icon: Icons.auto_awesome_rounded,
        title: 'خلصانة AI',
        subtitle: 'المساعد الذكي وأدواته',
        onTap: _openKhalasana,
      ),
    ];
  }

  Widget _buildActionTile(_ProfileAction action) {
    return Material(
      color: Sa7biTheme.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 9,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Sa7biTheme.border),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  gradient: Sa7biTheme.brandGradient,
                ),
                child: Icon(
                  action.icon,
                  color: Sa7biTheme.background,
                  size: 19,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      action.title,
                      textDirection: TextDirection.rtl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Sa7biTheme.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      action.subtitle,
                      textDirection: TextDirection.rtl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Sa7biTheme.textSecondary,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openReminders() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ReminderSettingsScreen(),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const SettingsScreen(),
      ),
    );
  }

  void _openOwnerProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const OwnerProfileScreen(),
      ),
    );
  }

  void _openDiagnostics() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const AppDiagnosticsScreen(),
      ),
    );
  }

  Future<void> _shareApp() async {
    try {
      await Share.share(
        MonetizationConfig.appDownloadUrl,
        subject: 'صاحبي AI',
      );
    } catch (_) {
      _showMessage('تعذر فتح المشاركة حاليًا.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final actions = _buildActions();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Column(
          children: [
            AppHeader(
              onProfileTap: widget.onProfileTap,
              onAudioTap: widget.onAudio,
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(
                        9,
                        4,
                        9,
                        7,
                      ),
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            _buildIdentityCard(),
                            const SizedBox(height: 7),
                            _buildAiStatusBar(),
                            const SizedBox(height: 7),
                            _buildCreditsSection(),
                            const SizedBox(height: 9),
                            GridView.builder(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              physics:
                                  const NeverScrollableScrollPhysics(),
                              itemCount: actions.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 7,
                                mainAxisSpacing: 7,
                                childAspectRatio: 1.75,
                              ),
                              itemBuilder: (context, index) {
                                return _buildActionTile(
                                  actions[index],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileAction {
  const _ProfileAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}
