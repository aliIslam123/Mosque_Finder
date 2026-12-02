// lib/features/notifications/notifications_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../data/models/community_post_model.dart';
import '../../data/models/settings_model.dart';
import '../../shared/widgets/empty_state_widget.dart';
import '../community/providers/community_provider.dart';
import '../settings/providers/settings_provider.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isArabic = settings.language == AppLanguage.arabic;
    final activities = ref.watch(communityProvider).activities;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceLowest,
        foregroundColor: AppColors.onSurface,
        elevation: 0,
        title: Text(
          isArabic ? 'التنبيهات والنشاطات' : 'Activity Alerts',
          style: AppTextStyles.headlineSm,
        ),
      ),
      body: activities.isEmpty
          ? EmptyStateWidget(
              icon: Icons.notifications_none_rounded,
              title: isArabic ? 'لا توجد تنبيهات حالياً' : 'No alerts yet',
              message: isArabic
                  ? 'ستظهر هنا تحديثات المساجد القريبة وتأكيدات المصلين'
                  : 'Nearby mosque updates and confirmations will appear here',
            )
          : ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: activities.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final item = activities[index];
                final isNegative =
                    item.type == CommunityActionType.reportMosque ||
                        item.type == CommunityActionType.reviewNegative;
                final icon = isNegative
                    ? Icons.warning_amber_rounded
                    : (item.type == CommunityActionType.addMosque
                        ? Icons.add_location_alt_rounded
                        : Icons.verified_rounded);
                final color = isNegative
                    ? AppColors.flagged
                    : (item.type == CommunityActionType.addMosque
                        ? AppColors.primary
                        : AppColors.verified);

                return InkWell(
                  borderRadius: AppSpacing.cardRadius,
                  onTap: item.mosqueId != null
                      ? () => context.push('/mosque/${item.mosqueId}')
                      : null,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLowest,
                      borderRadius: AppSpacing.cardRadius,
                      border: Border.all(
                          color: AppColors.outlineVariant.withAlpha(70)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: color.withAlpha(25),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: color, size: 20),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item.contributorName} • ${item.mosqueName}',
                                style: AppTextStyles.labelMd.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.statusLabel ?? item.neighborhood,
                                style: AppTextStyles.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          item.getRelativeTime(isArabic),
                          style: AppTextStyles.bodySm.copyWith(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
