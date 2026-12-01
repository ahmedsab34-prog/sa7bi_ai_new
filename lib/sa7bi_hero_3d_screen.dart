
import 'package:flutter/material.dart';

import 'theme/sa7bi_theme.dart';
import 'widgets/sa7bi_hero_identity.dart';
import 'widgets/sa7bi_subpage_app_bar.dart';

enum _HeroDisplayMode {
  identity,
  chestEnergy,
  iconEnergy,
}

class Sa7biHero3DScreen extends StatefulWidget {
  const Sa7biHero3DScreen({super.key});

  @override
  State<Sa7biHero3DScreen> createState() =>
      _Sa7biHero3DScreenState();
}

class _Sa7biHero3DScreenState
    extends State<Sa7biHero3DScreen> {
  _HeroDisplayMode _mode = _HeroDisplayMode.identity;

  Widget _buildHero() {
    switch (_mode) {
      case _HeroDisplayMode.identity:
        return const Sa7biHeroIdentity(
          mood: Sa7biHeroMood.neutral,
          animate: true,
          fit: BoxFit.contain,
        );

      case _HeroDisplayMode.chestEnergy:
        return Image.asset(
          'assets/3d/hero_identity/gifs/hero_chest_energy_pulse.gif',
          fit: BoxFit.contain,
          gaplessPlayback: true,
        );

      case _HeroDisplayMode.iconEnergy:
        return Image.asset(
          'assets/3d/hero_identity/gifs/hero_icon_energy_idle.gif',
          fit: BoxFit.contain,
          gaplessPlayback: true,
        );
    }
  }

  Widget _modeButton({
    required String label,
    required _HeroDisplayMode mode,
    required IconData icon,
  }) {
    final selected = _mode == mode;

    return selected
        ? FilledButton.icon(
            onPressed: () => setState(() => _mode = mode),
            icon: Icon(icon, size: 17),
            label: Text(label),
          )
        : OutlinedButton.icon(
            onPressed: () => setState(() => _mode = mode),
            icon: Icon(icon, size: 17),
            label: Text(label),
          );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Sa7biTheme.background,
        appBar: const Sa7biSubpageAppBar(
          title: 'صاحبي HERO',
          subtitle: 'هوية واحدة — وجه المؤسس ودرع صاحبي',
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 26),
            children: [
              Container(
                height: 440,
                padding: const EdgeInsets.all(9),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFF071426),
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(
                    color: Sa7biTheme.cyan.withValues(alpha: 0.45),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Sa7biTheme.cyan.withValues(alpha: 0.12),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: Center(
                  child: _buildHero(),
                ),
              ),
              const SizedBox(height: 17),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Sa7biTheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Sa7biTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'عرض هوية HERO',
                      style: TextStyle(
                        color: Sa7biTheme.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _modeButton(
                          label: 'الشخصية الأساسية',
                          mode: _HeroDisplayMode.identity,
                          icon: Icons.shield_rounded,
                        ),
                        _modeButton(
                          label: 'طاقة الدرع',
                          mode: _HeroDisplayMode.chestEnergy,
                          icon: Icons.bolt_rounded,
                        ),
                        _modeButton(
                          label: 'أيقونة خلّصانة',
                          mode: _HeroDisplayMode.iconEnergy,
                          icon: Icons.auto_awesome_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'الهوية المعتمدة ثابتة: وجه المؤسس، '
                      'الدرع، وكلمة «صاحبي». '
                      'تختلف المؤثرات والحركة فقط، '
                      'ولا توجد شخصية بديلة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Sa7biTheme.textSecondary,
                        fontSize: 11,
                        height: 1.8,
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
}
