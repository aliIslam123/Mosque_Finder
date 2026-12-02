// lib/features/community/community_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../shared/widgets/app_bar_widget.dart';
import '../../shared/widgets/photo_picker_field.dart';
import '../../shared/widgets/toast_widget.dart';
import '../../data/datasources/local/mock_mosque_datasource.dart';
import '../../data/models/community_post_model.dart';
import '../../data/models/mosque_model.dart';
import '../../data/models/settings_model.dart';
import '../mosques/providers/mosques_provider.dart';
import '../settings/providers/settings_provider.dart';
import 'providers/community_provider.dart';

class CommunityScreen extends ConsumerWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final communityState = ref.watch(communityProvider);
    final isArabic = settings.language == AppLanguage.arabic;
    final isRegistered = settings.isProfileRegistered;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: MosqueFinderAppBar(
        title: isArabic ? 'المجتمع' : 'Community',
        actions: [
          AppBarNotificationButton(
            onTap: () => context.push('/notifications'),
          ),
        ],
      ),
      body: !isRegistered
          ? _RegistrationGateView(isArabic: isArabic)
          : ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                // 1. Contributor Profile Card
                _buildProfileCard(context, ref, settings, isArabic),
                const SizedBox(height: AppSpacing.lg),

                // 2. Section Header: Actions & Contributions
                _buildActionsHeader(isArabic),
                const SizedBox(height: AppSpacing.sm),

                // 3. Three Action Cards
                _buildActionCard(
                  context: context,
                  title: isArabic ? 'إضافة مسجد أو مصلى جديد' : 'Add New Mosque or Musalla',
                  subtitle: isArabic
                      ? 'شارك موقع مصلى أو مسجد غير موجود على الخريطة'
                      : 'Share location of a mosque not yet on the map',
                  pointsBadge: isArabic ? '+5 نقاط مساهمة' : '+5 Contribution Points',
                  icon: Icons.add_location_alt_outlined,
                  iconColor: AppColors.primary,
                  iconBg: AppColors.primaryMuted,
                  onTap: () => _showAddMosqueSheet(context, ref, isArabic),
                ),
                const SizedBox(height: AppSpacing.sm),

                _buildActionCard(
                  context: context,
                  title: isArabic ? 'تأكيد وجود مسجد قريب' : 'Confirm Nearby Mosque',
                  subtitle: isArabic
                      ? 'ساعد في التحقق من صحة المساجد المضافة حديثاً'
                      : 'Help verify newly added mosques and facilities',
                  pointsBadge: isArabic ? '+10 نقاط لكل توثيق' : '+10 Points Per Verification',
                  icon: Icons.verified_outlined,
                  iconColor: AppColors.verified,
                  iconBg: AppColors.verifiedBg,
                  onTap: () => _showConfirmMosqueSheet(context, ref, isArabic),
                ),
                const SizedBox(height: AppSpacing.sm),

                _buildActionCard(
                  context: context,
                  title: isArabic ? 'الإبلاغ عن مسجد أو بيانات غير دقيقة' : 'Report Inaccurate Data',
                  subtitle: isArabic
                      ? 'أبلغ عن مسجد مغلق، مكرر أو موقع غير صحيح'
                      : 'Report closed, duplicate or inaccurate mosque info',
                  pointsBadge: isArabic ? 'مراجعة سريعة من المشرفين' : 'Quick Moderator Review',
                  icon: Icons.warning_amber_rounded,
                  iconColor: AppColors.flagged,
                  iconBg: AppColors.flaggedBg,
                  onTap: () => _showReportSheet(context, ref, isArabic),
                ),
                const SizedBox(height: AppSpacing.xl),

                // 4. Section Header: Community Activity Feed
                _buildFeedHeader(isArabic),
                const SizedBox(height: AppSpacing.sm),

                // Feed Filter Chips
                _buildFeedFilters(ref, communityState, isArabic),
                const SizedBox(height: AppSpacing.sm),

                // 5. Activity Feed Items
                ...communityState.filteredActivities.map((activity) {
                  return _buildFeedItem(context, activity, isArabic);
                }),
                const SizedBox(height: AppSpacing.xxl),
              ],
            ),
    );
  }

  Widget _buildProfileCard(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
    bool isArabic,
  ) {
    final initialLetter = settings.contributorName.isNotEmpty
        ? settings.contributorName[0]
        : (isArabic ? 'م' : 'M');

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.outlineVariant.withAlpha(80)),
        boxShadow: [
          BoxShadow(
            color: AppColors.onSurface.withAlpha(8),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Avatar with letter & checkmark
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryDark,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initialLetter,
                      style: AppTextStyles.headlineSm.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: AppColors.verified,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: AppSpacing.md),

              // Name & Points
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          settings.contributorName,
                          style: AppTextStyles.headlineSm.copyWith(fontSize: 16),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.verified, size: 14, color: AppColors.verified),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.stars_rounded, size: 16, color: AppColors.primary),
                        const SizedBox(width: 4),
                        Text(
                          isArabic
                              ? '${settings.contributionPoints} نقطة مساهمة'
                              : '${settings.contributionPoints} Contribution Points',
                          style: AppTextStyles.labelSm.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Edit Name / Info Button
              GestureDetector(
                onTap: () => _showEditProfileSheet(context, ref, settings, isArabic),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primaryMuted,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.edit_outlined, size: 14, color: AppColors.primary),
                      const SizedBox(width: 4),
                      Text(
                        isArabic ? 'تعديل' : 'Edit',
                        style: AppTextStyles.labelSm.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(height: 16, thickness: 0.6),

          // User details summary row
          Row(
            children: [
              Icon(Icons.contact_phone_outlined, size: 14, color: AppColors.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${settings.phone} • ${settings.email}',
                  style: AppTextStyles.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionsHeader(bool isArabic) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          isArabic ? 'الإجراءات والمساهمات' : 'Actions & Contributions',
          style: AppTextStyles.headlineSm.copyWith(fontSize: 16),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.primaryMuted,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.volunteer_activism_outlined, size: 12, color: AppColors.primary),
              const SizedBox(width: 4),
              Text(
                isArabic ? 'خدمة رواد المساجد' : 'Community Service',
                style: AppTextStyles.labelSm.copyWith(
                  color: AppColors.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String pointsBadge,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.outlineVariant.withAlpha(80)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppSpacing.cardRadius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                // Icon Box
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Icon(icon, color: iconColor, size: 24),
                ),
                const SizedBox(width: AppSpacing.md),

                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.labelLg.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTextStyles.bodySm.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.stars_rounded, size: 12, color: iconColor),
                          const SizedBox(width: 3),
                          Text(
                            pointsBadge,
                            style: AppTextStyles.labelSm.copyWith(
                              color: iconColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Arrow
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: AppColors.onSurfaceVariant.withAlpha(140),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeedHeader(bool isArabic) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          isArabic ? 'أحدث المساهمات المجتمعية' : 'Recent Community Activity',
          style: AppTextStyles.headlineSm.copyWith(fontSize: 16),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primaryMuted,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                isArabic ? 'بيانات حية' : 'Live',
                style: AppTextStyles.labelSm.copyWith(
                  color: AppColors.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              isArabic ? 'مصر • القاهرة والجيزة' : 'Egypt • Cairo',
              style: AppTextStyles.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFeedFilters(
      WidgetRef ref, CommunityState state, bool isArabic) {
    final items = <(CommunityActionType?, String)>[
      (null, isArabic ? 'الكل' : 'All'),
      (CommunityActionType.addMosque, isArabic ? 'مساجد جديدة' : 'Added'),
      (CommunityActionType.reviewPositive, isArabic ? 'تقييمات إيجابية' : 'Positive'),
      (CommunityActionType.reviewNegative, isArabic ? 'بلاغات' : 'Reports'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: items.map((entry) {
          final isSelected = state.filterType == entry.$1;
          return Padding(
            padding: const EdgeInsets.only(left: 6),
            child: ChoiceChip(
              label: Text(
                entry.$2,
                style: AppTextStyles.labelSm.copyWith(
                  color: isSelected ? Colors.white : AppColors.onSurfaceVariant,
                  fontWeight: FontWeight.bold,
                ),
              ),
              selected: isSelected,
              selectedColor: AppColors.primary,
              backgroundColor: AppColors.surfaceContainer,
              onSelected: (_) =>
                  ref.read(communityProvider.notifier).setFilter(entry.$1),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildFeedItem(
      BuildContext context, CommunityActivity item, bool isArabic) {
    final (IconData icon, Color color, Color bg) = switch (item.type) {
      CommunityActionType.addMosque => (
          Icons.add_business_rounded,
          AppColors.primary,
          AppColors.primaryMuted,
        ),
      CommunityActionType.confirmMosque ||
      CommunityActionType.reviewPositive => (
          Icons.thumb_up_alt_rounded,
          AppColors.verified,
          AppColors.verifiedBg,
        ),
      CommunityActionType.reportMosque ||
      CommunityActionType.reviewNegative => (
          Icons.flag_rounded,
          AppColors.flagged,
          AppColors.flaggedBg,
        ),
      CommunityActionType.updateFacility => (
          Icons.tune_rounded,
          AppColors.primary,
          AppColors.primaryMuted,
        ),
      CommunityActionType.updateInfo => (
          Icons.edit_note_rounded,
          AppColors.primary,
          AppColors.primaryMuted,
        ),
    };

    final actionVerb = switch (item.type) {
      CommunityActionType.addMosque => (isArabic ? 'أضاف ' : 'added '),
      CommunityActionType.confirmMosque => (isArabic ? 'أكد وجود ' : 'confirmed '),
      CommunityActionType.reviewPositive => (isArabic ? 'قيّم إيجابياً ' : 'reviewed '),
      CommunityActionType.reportMosque ||
      CommunityActionType.reviewNegative =>
        (isArabic ? 'أبلغ عن ' : 'reported '),
      CommunityActionType.updateInfo ||
      CommunityActionType.updateFacility =>
        (isArabic ? 'اقترح تعديلاً لـ ' : 'suggested edit for '),
    };

    return InkWell(
      borderRadius: AppSpacing.cardRadius,
      onTap: item.mosqueId != null
          ? () => context.push('/mosque/${item.mosqueId}')
          : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceLowest,
          borderRadius: AppSpacing.cardRadius,
          border: Border.all(color: AppColors.outlineVariant.withAlpha(70)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: AppTextStyles.labelMd.copyWith(
                        color: AppColors.onSurface,
                      ),
                      children: [
                        TextSpan(
                          text: '${item.contributorName} ',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextSpan(text: actionVerb),
                        TextSpan(
                          text: item.mosqueName,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.comment != null && item.comment!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      item.comment!,
                      style: AppTextStyles.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        '${item.neighborhood} • ${item.getRelativeTime(isArabic)}',
                        style: AppTextStyles.bodySm.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                      if (item.statusLabel != null) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: item.isPending
                                ? AppColors.unverifiedBg
                                : AppColors.verifiedBg,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.statusLabel!,
                            style: AppTextStyles.labelSm.copyWith(
                              color: item.isPending
                                  ? AppColors.unverified
                                  : AppColors.verified,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddMosqueSheet(BuildContext context, WidgetRef ref, bool isArabic) {
    final settings = ref.read(settingsProvider);
    if (!settings.isProfileRegistered) {
      showAppToast(
        context,
        isArabic
            ? 'يرجى تسجيل بياناتك أولاً لإضافة المساجد'
            : 'Please register your details first',
        icon: Icons.lock_outline,
      );
      return;
    }
    context.push('/add-mosque');
  }

  void _showConfirmMosqueSheet(
      BuildContext context, WidgetRef ref, bool isArabic) {
    _showCommunityReviewSheet(context, ref, isArabic, isPositive: true);
  }

  void _showReportSheet(BuildContext context, WidgetRef ref, bool isArabic) {
    _showCommunityReviewSheet(context, ref, isArabic, isPositive: false);
  }

  void _showCommunityReviewSheet(
    BuildContext context,
    WidgetRef ref,
    bool isArabic, {
    required bool isPositive,
  }) {
    final settings = ref.read(settingsProvider);
    if (!settings.isProfileRegistered) {
      showAppToast(
        context,
        isArabic
            ? 'يرجى تسجيل بياناتك أولاً للمشاركة في المجتمع'
            : 'Please register your details first',
        icon: Icons.lock_outline,
      );
      return;
    }

    final allMosques = ref.read(mosquesStreamProvider).valueOrNull ??
        MockMosqueDataSource.getAll();
    if (allMosques.isEmpty) return;

    // For confirmation, prefer unverified mosques first
    final sortedMosques = List<MosqueModel>.from(allMosques);
    if (isPositive) {
      sortedMosques.sort((a, b) {
        if (a.status == MosqueStatus.unverified &&
            b.status != MosqueStatus.unverified) {
          return -1;
        }
        if (b.status == MosqueStatus.unverified &&
            a.status != MosqueStatus.unverified) {
          return 1;
        }
        return a.distance.compareTo(b.distance);
      });
    }

    MosqueModel selectedMosque = sortedMosques.first;
    final commentCtrl = TextEditingController();
    int rating = isPositive ? 5 : 1;
    String? photoBase64;
    bool showPhotoError = false;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
                top: AppSpacing.lg,
                left: AppSpacing.lg,
                right: AppSpacing.lg,
              ),
              decoration: const BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: BorderRadius.vertical(
                    top: Radius.circular(AppSpacing.radiusXl)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.outline.withAlpha(80),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Icon(
                          isPositive
                              ? Icons.verified_rounded
                              : Icons.warning_amber_rounded,
                          color: isPositive
                              ? AppColors.verified
                              : AppColors.flagged,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isPositive
                                ? (isArabic
                                    ? 'تأكيد / تقييم إيجابي لمسجد بصورة'
                                    : 'Confirm / Positive Review + Photo')
                                : (isArabic
                                    ? 'إبلاغ / تقييم سلبي لمسجد بصورة'
                                    : 'Report / Negative Review + Photo'),
                            style: AppTextStyles.headlineSm,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Select ANY Mosque Dropdown
                    DropdownButtonFormField<String>(
                      initialValue: selectedMosque.id,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: isArabic ? 'اختر المسجد *' : 'Select Mosque *',
                        filled: true,
                        fillColor: AppColors.surfaceContainer,
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: sortedMosques.map((m) {
                        return DropdownMenuItem<String>(
                          value: m.id,
                          child: Text(
                            '${isArabic ? m.nameAr : m.nameEn} (${m.neighborhood})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (id) {
                        if (id == null) return;
                        setSheetState(() {
                          selectedMosque = sortedMosques
                              .firstWhere((m) => m.id == id);
                        });
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Star Rating
                    Row(
                      children: [
                        Text(
                          isArabic ? 'التقييم:' : 'Rating:',
                          style: AppTextStyles.labelMd,
                        ),
                        const SizedBox(width: 8),
                        ...List.generate(5, (i) {
                          final star = i + 1;
                          return IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32),
                            icon: Icon(
                              star <= rating
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              color: Colors.amber,
                              size: 26,
                            ),
                            onPressed: () =>
                                setSheetState(() => rating = star),
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Mandatory Photo Picker
                    PhotoPickerField(
                      photoBase64: photoBase64,
                      showError: showPhotoError,
                      isArabic: isArabic,
                      onPhotoChanged: (b64) {
                        setSheetState(() {
                          photoBase64 = b64;
                          if (b64 != null) showPhotoError = false;
                        });
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    TextField(
                      controller: commentCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: isArabic
                            ? 'التعليق أو الملاحظة *'
                            : 'Comment or Note *',
                        hintText: isPositive
                            ? (isArabic
                                ? 'اكتب رأيك في المسجد ومرافقه...'
                                : 'Write your positive review...')
                            : (isArabic
                                ? 'وضح المشكلة أو سبب البلاغ...'
                                : 'Explain the issue...'),
                        filled: true,
                        fillColor: AppColors.surfaceContainer,
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                if (decodePhotoBase64(photoBase64) == null) {
                                  setSheetState(() => showPhotoError = true);
                                  return;
                                }
                                final comment = commentCtrl.text.trim();
                                if (comment.isEmpty) {
                                  showAppToast(
                                    context,
                                    isArabic
                                        ? 'يرجى كتابة تعليق مع الصورة'
                                        : 'Please write a comment',
                                  );
                                  return;
                                }
                                setSheetState(() => isSubmitting = true);
                                try {
                                  await ref
                                      .read(communityProvider.notifier)
                                      .submitReview(
                                        mosque: selectedMosque,
                                        isPositive: isPositive,
                                        rating: rating,
                                        comment: comment,
                                        photoBase64: photoBase64!,
                                      );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (context.mounted) {
                                    showAppToast(
                                      context,
                                      isPositive
                                          ? (isArabic
                                              ? 'تم نشر تأكيدك وصورتك للجميع (+10 نقاط)'
                                              : 'Confirmation published (+10 pts)')
                                          : (isArabic
                                              ? 'تم إرسال البلاغ مع الصورة (+5 نقاط)'
                                              : 'Report submitted with photo (+5 pts)'),
                                      icon: Icons.stars_rounded,
                                    );
                                  }
                                } catch (_) {
                                  setSheetState(() => isSubmitting = false);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isPositive
                              ? AppColors.verified
                              : AppColors.flagged,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                        ),
                        child: isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : Text(
                                isPositive
                                    ? (isArabic
                                        ? 'نشر التأكيد والتقييم (+10 نقاط)'
                                        : 'Publish Confirmation (+10)')
                                    : (isArabic
                                        ? 'إرسال البلاغ بالصورة (+5 نقاط)'
                                        : 'Submit Report (+5)'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                      ),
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

  void _showEditProfileSheet(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
    bool isArabic,
  ) {
    final nameCtrl = TextEditingController(text: settings.contributorName);
    final phoneCtrl = TextEditingController(text: settings.phone);
    final emailCtrl = TextEditingController(text: settings.email);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
            top: AppSpacing.lg,
            left: AppSpacing.lg,
            right: AppSpacing.lg,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surfaceLowest,
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.outline.withAlpha(80),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                isArabic ? 'تعديل بيانات المساهم' : 'Edit Contributor Info',
                style: AppTextStyles.headlineSm,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: isArabic ? 'الاسم الكامل' : 'Full Name',
                  filled: true,
                  fillColor: AppColors.surfaceContainer,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: isArabic ? 'رقم الهاتف' : 'Phone Number',
                  filled: true,
                  fillColor: AppColors.surfaceContainer,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: isArabic ? 'البريد الإلكتروني' : 'Email Address',
                  filled: true,
                  fillColor: AppColors.surfaceContainer,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    final newName = nameCtrl.text.trim();
                    final newPhone = phoneCtrl.text.trim();
                    final newEmail = emailCtrl.text.trim();

                    if (newName.isEmpty || newPhone.isEmpty || newEmail.isEmpty) {
                      showAppToast(
                        context,
                        isArabic ? 'يرجى ملء جميع الحقول المطلوبة' : 'Please fill all fields',
                      );
                      return;
                    }

                    ref.read(settingsProvider.notifier).updateProfile(
                          name: newName,
                          phone: newPhone,
                          email: newEmail,
                        );

                    Navigator.pop(ctx);
                    showAppToast(
                      context,
                      isArabic ? 'تم تحديث البيانات بنجاح' : 'Info updated successfully',
                      icon: Icons.check_circle_outline,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                  ),
                  child: Text(isArabic ? 'حفظ البيانات' : 'Save Info'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Registration & Onboarding Gate View ──────────────────────────────────
class _RegistrationGateView extends ConsumerStatefulWidget {
  final bool isArabic;
  const _RegistrationGateView({required this.isArabic});

  @override
  ConsumerState<_RegistrationGateView> createState() => _RegistrationGateViewState();
}

class _RegistrationGateViewState extends ConsumerState<_RegistrationGateView> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _submitRegistration() {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim();

    ref.read(settingsProvider.notifier).updateProfile(
          name: name,
          phone: phone,
          email: email,
        );

    showAppToast(
      context,
      widget.isArabic
          ? 'مرحباً بك! تم تسجيلك بنجاح وحصلت على +45 نقطة ترحيبية'
          : 'Welcome! Registration complete (+45 welcome points)',
      icon: Icons.stars_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            const SizedBox(height: AppSpacing.sm),

            // Lock / Shield Icon
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.primaryMuted,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primary.withAlpha(60), width: 2),
              ),
              child: const Icon(
                Icons.how_to_reg_rounded,
                size: 42,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Title
            Text(
              isArabic ? 'الانضمام لمجتمع روّاد المساجد' : 'Join Mosque Community',
              style: AppTextStyles.headlineSm.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),

            // Description
            Text(
              isArabic
                  ? 'مجتمع مساجد الحي مخصص للمصلين المعتمدين. يُشترط إدخال الاسم ورقم الهاتف والبريد الإلكتروني للوصول إلى الخلاصة الحية، إضافة مساجد جديدة، وتأكيد المواقيت.'
                  : 'The community is reserved for verified members. Please enter your name, phone, and email to view contributions and participate.',
              style: AppTextStyles.bodyMd.copyWith(
                color: AppColors.onSurfaceVariant,
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),

            // Input Fields Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: AppSpacing.cardRadius,
                border: Border.all(color: AppColors.outlineVariant.withAlpha(80)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.onSurface.withAlpha(8),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Name Field
                  TextFormField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: isArabic ? 'الاسم الكامل *' : 'Full Name *',
                      prefixIcon: const Icon(Icons.person_outline, color: AppColors.primary),
                      hintText: isArabic ? 'مثال: أحمد محمد' : 'e.g. Ahmed Mohamed',
                      filled: true,
                      fillColor: AppColors.surfaceContainer,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().length < 3) {
                        return isArabic
                            ? 'يرجى كتابة اسم صحيح (3 أحرف على الأقل)'
                            : 'Please enter a valid name (3+ chars)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Phone Field
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: isArabic ? 'رقم الهاتف *' : 'Phone Number *',
                      prefixIcon: const Icon(Icons.phone_outlined, color: AppColors.primary),
                      hintText: '01xxxxxxxxx',
                      filled: true,
                      fillColor: AppColors.surfaceContainer,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().length < 8) {
                        return isArabic
                            ? 'يرجى إدخال رقم هاتف صالح'
                            : 'Please enter a valid phone number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Email Field
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: isArabic ? 'البريد الإلكتروني *' : 'Email Address *',
                      prefixIcon: const Icon(Icons.email_outlined, color: AppColors.primary),
                      hintText: 'user@example.com',
                      filled: true,
                      fillColor: AppColors.surfaceContainer,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (val) {
                      if (val == null || !val.contains('@') || !val.contains('.')) {
                        return isArabic
                            ? 'يرجى إدخال بريد إلكتروني صحيح'
                            : 'Please enter a valid email address';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Benefits Checklist Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.verifiedBg,
                borderRadius: AppSpacing.cardRadius,
                border: Border.all(color: AppColors.verified.withAlpha(60)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.stars_rounded, color: AppColors.verified, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        isArabic ? 'مميزات الانضمام للمجتمع:' : 'Community Benefits:',
                        style: AppTextStyles.labelMd.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.verified,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildBenefitRow(isArabic ? 'الحصول فوراً على +45 نقطة مساهمة ترحيبية' : '+45 Welcome Contribution Points'),
                  _buildBenefitRow(isArabic ? 'صلاحية إضافة مساجد ومصليات جديدة على الخريطة' : 'Ability to add new mosques and musallas'),
                  _buildBenefitRow(isArabic ? 'توثيق وتأكيد مواقيت الأذان والإقامة ومصلى السيدات' : 'Confirm prayer times & women facilities'),
                  _buildBenefitRow(isArabic ? 'كسب أوسمة تقديرية ورتب مجتمعية للمساهمين' : 'Earn community recognition badges'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _submitRegistration,
                icon: const Icon(Icons.check_circle_outline_rounded, size: 20),
                label: Text(
                  isArabic ? 'تأكيد البيانات والانضمام للمجتمع (+45 نقطة)' : 'Register & Join (+45 pts)',
                  style: AppTextStyles.labelLg.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefitRow(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          const Icon(Icons.check_circle, size: 14, color: AppColors.verified),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodySm.copyWith(
                color: AppColors.onSurface,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
