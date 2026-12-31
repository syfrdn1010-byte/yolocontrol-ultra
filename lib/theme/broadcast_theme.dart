import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class BroadcastColors {
  static const Color bg = Color(0xFF090C12);
  static const Color surface = Color(0xFF111622);
  static const Color surfaceElevated = Color(0xFF192132);
  static const Color border = Color(0xFF26324A);
  static const Color borderSubtle = Color(0xFF1B2436);

  static const Color textPrimary = Color(0xFFF3F6FC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // Broadcast Tally & Accent Colors
  static const Color tallyProgram = Color(0xFFEF4444); // Red - PGM / LIVE
  static const Color tallyPreview = Color(0xFF3B82F6); // Blue - PVW
  static const Color tallyMulti = Color(0xFF10B981); // Emerald - Multi / Active
  static const Color accentCyan = Color(0xFF06B6D4); // Brand / Control accent
  static const Color warningAmber = Color(0xFFF59E0B); // FTB / Replay / Alert
  static const Color purpleAccent = Color(0xFF8B5CF6); // PTZ / Media
}

class BroadcastTheme {
  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: BroadcastColors.bg,
      colorScheme: const ColorScheme.dark(
        primary: BroadcastColors.accentCyan,
        secondary: BroadcastColors.tallyPreview,
        surface: BroadcastColors.surface,
        error: BroadcastColors.tallyProgram,
        onPrimary: Colors.black,
        onSurface: BroadcastColors.textPrimary,
      ),
      cardTheme: CardThemeData(
        color: BroadcastColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: BroadcastColors.borderSubtle),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: BroadcastColors.surface,
        indicatorColor: BroadcastColors.accentCyan.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? BroadcastColors.accentCyan
                : BroadcastColors.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected
                ? BroadcastColors.accentCyan
                : BroadcastColors.textSecondary,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: BroadcastColors.surface,
        indicatorColor: BroadcastColors.accentCyan.withValues(alpha: 0.18),
        selectedIconTheme: const IconThemeData(
          color: BroadcastColors.accentCyan,
          size: 22,
        ),
        unselectedIconTheme: const IconThemeData(
          color: BroadcastColors.textSecondary,
          size: 22,
        ),
        selectedLabelTextStyle: const TextStyle(
          color: BroadcastColors.accentCyan,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: const TextStyle(
          color: BroadcastColors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BroadcastColors.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: BroadcastColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: BroadcastColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: BroadcastColors.accentCyan, width: 1.5),
        ),
        labelStyle: const TextStyle(color: BroadcastColors.textSecondary, fontSize: 13),
        hintStyle: const TextStyle(color: BroadcastColors.textMuted, fontSize: 13),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: BroadcastColors.accentCyan,
        inactiveTrackColor: BroadcastColors.border,
        thumbColor: BroadcastColors.textPrimary,
        overlayColor: BroadcastColors.accentCyan.withValues(alpha: 0.2),
        trackHeight: 5,
      ),
      dividerColor: BroadcastColors.borderSubtle,
    );
  }
}

class StudioCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? backgroundColor;

  const StudioCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderColor,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? BroadcastColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor ?? BroadcastColors.borderSubtle,
          width: 1,
        ),
      ),
      child: child,
    );
  }
}

class SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color iconColor;

  const SectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.iconColor = BroadcastColors.accentCyan,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 17, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: BroadcastColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: BroadcastColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class TactilePad extends StatelessWidget {
  final String label;
  final String? subtitle;
  final IconData? icon;
  final bool isActive;
  final Color activeColor;
  final VoidCallback onTap;
  final double minHeight;

  const TactilePad({
    super.key,
    required this.label,
    this.subtitle,
    this.icon,
    this.isActive = false,
    this.activeColor = BroadcastColors.accentCyan,
    required this.onTap,
    this.minHeight = 54,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive
          ? activeColor.withValues(alpha: 0.22)
          : BroadcastColors.surfaceElevated,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          constraints: BoxConstraints(minHeight: minHeight),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isActive ? activeColor : BroadcastColors.border,
              width: isActive ? 1.5 : 1,
            ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.22),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 18,
                  color: isActive ? activeColor : BroadcastColors.textSecondary,
                ),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: icon != null
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isActive
                            ? BroadcastColors.textPrimary
                            : BroadcastColors.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isActive
                              ? activeColor
                              : BroadcastColors.textMuted,
                          fontSize: 10.5,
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
}

String formatDurationHms(Duration d) {
  final h = d.inHours.toString().padLeft(2, '0');
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}
