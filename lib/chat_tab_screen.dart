
import 'package:flutter/material.dart';

import 'chat_screen.dart';
import 'profile_screen.dart';
import 'social_community_hub_screen.dart';
import 'widgets/app_header.dart';
import 'widgets/audio_center_with_header.dart';

/// تبويب الشات الرئيسي يفتح محادثة صاحبي AI مباشرة،
/// مع مدخل واضح إلى صاحبي Connect.
class ChatTabScreen extends StatelessWidget {
  const ChatTabScreen({super.key});

  void _openConnect(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const SocialCommunityHubScreen(),
      ),
    );
  }

  void _openProfile(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (profileContext) {
          return ProfileScreen(
            onProfileTap: () {
              Navigator.of(profileContext).maybePop();
            },
            onAudio: () => _openAudioCenter(context),
          );
        },
      ),
    );
  }

  void _openAudioCenter(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return AudioCenterWithHeader(
            onProfileTap: () => _openProfile(context),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070A10),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF0C1018),
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text(
          'محادثة صاحبي AI',
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'صاحبي Connect',
            onPressed: () => _openConnect(context),
            icon: const Icon(
              Icons.people_alt_rounded,
              color: Color(0xFFFFD76A),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: SizedBox(
            height: 56,
            child: AppHeader(
              onProfileTap: () => _openProfile(context),
              onAudioTap: () => _openAudioCenter(context),
            ),
          ),
        ),
      ),
      body: const ChatScreen(
        embedded: true,
      ),
    );
  }
}
