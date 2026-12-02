// lib/features/mosque_detail/mosque_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/toast_widget.dart';
import '../../shared/widgets/photo_picker_field.dart';
import '../../data/datasources/local/mock_mosque_datasource.dart';
import '../../data/datasources/remote/firestore_mosque_datasource.dart';
import '../../data/models/mosque_model.dart';
import '../../data/models/mosque_review_model.dart';
import '../../data/models/settings_model.dart';
import '../settings/providers/settings_provider.dart';
import '../mosques/providers/mosques_provider.dart';
import '../community/providers/community_provider.dart';

class MosqueDetailScreen extends ConsumerStatefulWidget {
  final String mosqueId;

  const MosqueDetailScreen({
    super.key,
    required this.mosqueId,
  });

  @override
  ConsumerState<MosqueDetailScreen> createState() => _MosqueDetailScreenState();
}

class _MosqueDetailScreenState extends ConsumerState<MosqueDetailScreen> {
  late MosqueModel _mosque;

  @override
  void initState() {
    super.initState();
    _loadMosque();
  }

  void _loadMosque() {
    final found = MockMosqueDataSource.getById(widget.mosqueId);
    if (found != null) {
      _mosque = found;
    } else {
      _mosque = MockMosqueDataSource.getAll().first;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final isArabic = settings.language == AppLanguage.arabic;

    // Sync with live Firestore mosque list
    final liveMosques = ref.watch(mosquesStreamProvider).valueOrNull;
    if (liveMosques != null && liveMosques.isNotEmpty) {
      final match = liveMosques.where((m) => m.id == widget.mosqueId);
      if (match.isNotEmpty) {
        _mosque = match.first;
      }
    }

    final reviewsAsync = ref.watch(mosqueReviewsProvider(_mosque.id));
    final isBookmarked = settings.favoriteMosqueIds.contains(_mosque.id);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Elegant Sliver App Bar with Header
          _buildSliverAppBar(context, isArabic, isBookmarked),

          // Mosque Content Body
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title, Status, and Location Card
                  _buildHeaderCard(isArabic),
                  const SizedBox(height: AppSpacing.md),

                  // Primary Action Buttons (Navigate, Share, Confirm)
                  _buildActionButtons(isArabic),
                  const SizedBox(height: AppSpacing.lg),

                  // Facilities Section
                  _buildFacilitiesCard(isArabic),
                  const SizedBox(height: AppSpacing.lg),

                  // Prayer Times Card
                  _buildPrayerTimesCard(isArabic),
                  const SizedBox(height: AppSpacing.lg),

                  // Iqama Times Card
                  _buildIqamaTimesCard(isArabic),
                  const SizedBox(height: AppSpacing.lg),

                  // Community Verification Card
                  _buildCommunityCard(isArabic),
                  const SizedBox(height: AppSpacing.lg),

                  // Community Reviews & Photos Section
                  _buildReviewsSection(reviewsAsync, isArabic),
                  const SizedBox(height: AppSpacing.lg),

                  // Report or Suggest Update Section
                  _buildReportCard(isArabic),
                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(
      BuildContext context, bool isArabic, bool isBookmarked) {
    final mosquePhotoBytes = decodePhotoBase64(_mosque.photoBase64);
    return SliverAppBar(
      expandedHeight: mosquePhotoBytes != null ? 220 : 180,
      pinned: true,
      elevation: 0,
      backgroundColor: AppColors.primary,
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(220),
            shape: BoxShape.circle,
          ),
          child: Icon(
            isArabic ? Icons.arrow_forward_ios_rounded : Icons.arrow_back_ios_new_rounded,
            color: AppColors.onSurface,
            size: 16,
          ),
        ),
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/nearby');
          }
        },
      ),
      actions: [
        // Bookmark button
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(220),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
              color: isBookmarked ? AppColors.primary : AppColors.onSurface,
              size: 20,
            ),
          ),
          onPressed: () async {
            final added = await ref
                .read(settingsProvider.notifier)
                .toggleFavorite(_mosque.id);
            if (!context.mounted) return;
            showAppToast(
              context,
              added
                  ? (isArabic ? 'تمت إضافة المسجد للمفضلة' : 'Saved to favorites')
                  : (isArabic ? 'تمت الإزالة من المفضلة' : 'Removed from favorites'),
              icon: added ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
            );
          },
        ),
        // Share button
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(220),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.share_outlined,
              color: AppColors.onSurface,
              size: 18,
            ),
          ),
          onPressed: () {
            Share.share(
              '${_mosque.nameAr}\n${_mosque.address}\nمستكشف المساجد - دليلك لمساجد الحي',
            );
          },
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Gradient Background or Mosque Photo
            if (mosquePhotoBytes != null)
              GestureDetector(
                onTap: () => showFullScreenPhoto(
                  context,
                  mosquePhotoBytes,
                  isArabic ? _mosque.nameAr : _mosque.nameEn,
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(mosquePhotoBytes, fit: BoxFit.cover),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withAlpha(60),
                            Colors.black.withAlpha(180),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      AppColors.primaryDark,
                      AppColors.primary,
                    ],
                  ),
                ),
              ),
            // Decorative Mosque Silhouette Pattern
            Positioned(
              right: -30,
              bottom: -20,
              child: Opacity(
                opacity: 0.15,
                child: Icon(
                  Icons.mosque_rounded,
                  size: 220,
                  color: Colors.white,
                ),
              ),
            ),
            // Header Content
            Positioned(
              bottom: AppSpacing.lg,
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatusBadge(status: _mosque.status, small: true),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    isArabic ? _mosque.nameAr : _mosque.nameEn,
                    style: AppTextStyles.headlineLg.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard(bool isArabic) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.outlineVariant.withAlpha(80)),
        boxShadow: [
          BoxShadow(
            color: AppColors.onSurface.withAlpha(8),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Address Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryMuted,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: const Icon(Icons.location_on_rounded, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _mosque.neighborhood,
                      style: AppTextStyles.labelLg.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _mosque.address,
                      style: AppTextStyles.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24, thickness: 0.8),

          // Distance and Next Prayer
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildHeaderStat(
                label: isArabic ? 'المسافة' : 'Distance',
                value: _mosque.distanceText,
                icon: Icons.near_me_rounded,
              ),
              Container(
                height: 30,
                width: 1,
                color: AppColors.outlineVariant.withAlpha(80),
              ),
              _buildHeaderStat(
                label: isArabic ? 'الصلاة القادمة' : 'Next Prayer',
                value: '${_mosque.nextPrayerName} (${_mosque.nextIqamaTime})',
                icon: Icons.access_time_filled_rounded,
              ),
              Container(
                height: 30,
                width: 1,
                color: AppColors.outlineVariant.withAlpha(80),
              ),
              _buildHeaderStat(
                label: isArabic ? 'تأكيدات' : 'Confirmed',
                value: '${_mosque.communityConfirmations}',
                icon: Icons.verified_user_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderStat({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: AppColors.primary),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTextStyles.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: AppTextStyles.labelMd.copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(bool isArabic) {
    return Column(
      children: [
        // Primary Directions Button
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: () {
              showAppToast(
                context,
                isArabic
                    ? 'جارٍ تشغيل تطبيق الملاحة للوصول إلى ${_mosque.nameAr}...'
                    : 'Opening navigation app for ${_mosque.nameEn}...',
                icon: Icons.navigation_rounded,
              );
            },
            icon: const Icon(Icons.navigation_rounded, size: 20),
            label: Text(
              isArabic ? 'الاتجاهات عبر الخرائط' : 'Directions with Maps',
              style: AppTextStyles.labelLg.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Secondary Row: Community Confirm & Suggest Edit
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _confirmMosque(isArabic),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(
                  isArabic ? 'تأكيد صحة المسجد' : 'Confirm Mosque',
                  style: AppTextStyles.labelMd.copyWith(fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.verified,
                  side: const BorderSide(color: AppColors.verified, width: 1.2),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showSuggestEditSheet(isArabic),
                icon: const Icon(Icons.edit_note_rounded, size: 20),
                label: Text(
                  isArabic ? 'اقتراح تعديل' : 'Suggest Edit',
                  style: AppTextStyles.labelMd.copyWith(fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.onSurface,
                  side: BorderSide(color: AppColors.outlineVariant.withAlpha(150)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFacilitiesCard(bool isArabic) {
    final f = _mosque.facilities;
    final facilitiesList = [
      (Icons.woman_rounded, isArabic ? 'مصلى سيدات' : "Women's Prayer Area", f.womenPrayerArea),
      (Icons.water_drop_rounded, isArabic ? 'أماكن وضوء مهيأة' : 'Wudu Facilities', f.wuduFacilities),
      (Icons.local_parking_rounded, isArabic ? 'مواقف سيارات' : 'Car Parking', f.parking),
      (Icons.accessible_rounded, isArabic ? 'تسهيلات ذوي الاحتياجات' : 'Wheelchair Access', f.wheelchairAccess),
      (Icons.ac_unit_rounded, isArabic ? 'تكييف هواء' : 'Air Conditioning', f.airConditioning),
      (Icons.library_books_rounded, isArabic ? 'مكتبة إسلامية' : 'Islamic Library', f.library),
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.outlineVariant.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_box_outlined, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                isArabic ? 'المرافق والخدمات المتوفرة' : 'Available Facilities',
                style: AppTextStyles.headlineSm.copyWith(fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 44,
            ),
            itemCount: facilitiesList.length,
            itemBuilder: (context, index) {
              final item = facilitiesList[index];
              final available = item.$3;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: available ? AppColors.verifiedBg : AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(
                    color: available ? AppColors.verified.withAlpha(60) : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      item.$1,
                      size: 18,
                      color: available ? AppColors.verified : AppColors.onSurfaceVariant.withAlpha(120),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.$2,
                        style: AppTextStyles.labelSm.copyWith(
                          color: available ? AppColors.verified : AppColors.onSurfaceVariant.withAlpha(140),
                          fontWeight: available ? FontWeight.bold : FontWeight.normal,
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (available)
                      const Icon(Icons.check_circle_rounded, size: 14, color: AppColors.verified),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerTimesCard(bool isArabic) {
    final pt = _mosque.prayerTimes;
    final prayers = [
      (isArabic ? 'الفجر' : 'Fajr', pt.fajr, Icons.nightlight_round),
      (isArabic ? 'الشروق' : 'Sunrise', pt.sunrise, Icons.wb_sunny_outlined),
      (isArabic ? 'الظهر' : 'Dhuhr', pt.dhuhr, Icons.wb_sunny_rounded),
      (isArabic ? 'العصر' : 'Asr', pt.asr, Icons.wb_twighlight),
      (isArabic ? 'المغرب' : 'Maghrib', pt.maghrib, Icons.nights_stay_outlined),
      (isArabic ? 'العشاء' : 'Isha', pt.isha, Icons.nights_stay_rounded),
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.outlineVariant.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule_rounded, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                isArabic ? 'مواقيت الأذان اليومية' : 'Daily Prayer Times',
                style: AppTextStyles.headlineSm.copyWith(fontSize: 16),
              ),
              const Spacer(),
              Text(
                isArabic ? 'حسب التوقيت المحلي' : 'Local Time',
                style: AppTextStyles.labelSm.copyWith(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: prayers.map((p) {
              final isDhuhr = p.$1 == (isArabic ? 'الظهر' : 'Dhuhr');
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: isDhuhr ? AppColors.primaryMuted : AppColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: isDhuhr
                        ? Border.all(color: AppColors.primary.withAlpha(120), width: 1.2)
                        : null,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        p.$3,
                        size: 14,
                        color: isDhuhr ? AppColors.primary : AppColors.onSurfaceVariant,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p.$1,
                        style: AppTextStyles.labelSm.copyWith(
                          color: isDhuhr ? AppColors.primary : AppColors.onSurfaceVariant,
                          fontWeight: isDhuhr ? FontWeight.bold : FontWeight.normal,
                          fontSize: 10,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        p.$2,
                        style: AppTextStyles.labelSm.copyWith(
                          color: isDhuhr ? AppColors.primary : AppColors.onSurface,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildIqamaTimesCard(bool isArabic) {
    final iq = _mosque.iqamaTimes;
    final iqamaList = [
      (isArabic ? 'الفجر' : 'Fajr', iq.fajr),
      (isArabic ? 'الظهر' : 'Dhuhr', iq.dhuhr),
      (isArabic ? 'العصر' : 'Asr', iq.asr),
      (isArabic ? 'المغرب' : 'Maghrib', iq.maghrib),
      (isArabic ? 'العشاء' : 'Isha', iq.isha),
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer.withAlpha(50),
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.primary.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.timer_outlined, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                isArabic ? 'مواقيت الإقامة الفعلية' : 'Actual Iqama Times',
                style: AppTextStyles.headlineSm.copyWith(
                  fontSize: 16,
                  color: AppColors.primary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                ),
                child: Text(
                  isArabic ? 'موثقة مجتمعياً' : 'Community Verified',
                  style: AppTextStyles.labelSm.copyWith(
                    color: Colors.white,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: iqamaList.map((item) {
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withAlpha(15),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(
                        item.$1,
                        style: AppTextStyles.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.$2,
                        style: AppTextStyles.labelSm.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildCommunityCard(bool isArabic) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.outlineVariant.withAlpha(80)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.verifiedBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.people_alt_rounded, color: AppColors.verified, size: 24),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isArabic ? 'موثوقية بيانات المسجد' : 'Mosque Reliability',
                  style: AppTextStyles.labelLg.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  isArabic
                      ? 'تم تأكيد مواقيت ومرافق هذا المسجد من ${_mosque.communityConfirmations} مصلين في الحي.'
                      : 'Confirmed by ${_mosque.communityConfirmations} neighborhood worshippers.',
                  style: AppTextStyles.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewsSection(
      AsyncValue<List<MosqueReviewModel>> reviewsAsync, bool isArabic) {
    final reviews = reviewsAsync.valueOrNull ?? const <MosqueReviewModel>[];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.outlineVariant.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.rate_review_outlined,
                  color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isArabic
                      ? 'تقييمات وصور المصلين (${reviews.length})'
                      : 'Worshipper Reviews & Photos (${reviews.length})',
                  style: AppTextStyles.labelLg
                      .copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isArabic
                ? 'لضمان المصداقية، أي تقييم إيجابي أو سلبي يُشترط إرفاق صورة حقيقية معه.'
                : 'Every positive or negative review requires a real photo attachment.',
            style: AppTextStyles.bodySm.copyWith(
              color: AppColors.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Add Positive / Negative Review Buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _openReviewModal(isArabic, isPositive: true),
                  icon: const Icon(Icons.thumb_up_alt_rounded, size: 16),
                  label: Text(
                    isArabic ? 'تقييم إيجابي بصورة' : 'Positive + Photo',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.verified,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      _openReviewModal(isArabic, isPositive: false),
                  icon: const Icon(Icons.thumb_down_alt_rounded,
                      size: 16, color: AppColors.flagged),
                  label: Text(
                    isArabic ? 'تقييم سلبي بصورة' : 'Negative + Photo',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.flagged,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.flagged),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          if (reviewsAsync.isLoading && reviews.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (reviews.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              child: Text(
                isArabic
                    ? 'لا توجد تقييمات مصورة لهذا المسجد بعد. كن أول من يوثّقه بصورة!'
                    : 'No photo reviews yet. Be the first to review with a photo!',
                style: AppTextStyles.bodySm
                    .copyWith(color: AppColors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            )
          else
            ...reviews.map((rev) {
              final photoBytes = decodePhotoBase64(rev.photoBase64);
              return Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(
                    color: (rev.isPositive
                            ? AppColors.verified
                            : AppColors.flagged)
                        .withAlpha(50),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          rev.isPositive
                              ? Icons.thumb_up_rounded
                              : Icons.thumb_down_rounded,
                          size: 16,
                          color: rev.isPositive
                              ? AppColors.verified
                              : AppColors.flagged,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            rev.authorName,
                            style: AppTextStyles.labelMd
                                .copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(
                            5,
                            (i) => Icon(
                              i < rev.rating
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              size: 14,
                              color: Colors.amber,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (rev.reason != null && rev.reason!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        rev.reason!,
                        style: AppTextStyles.labelSm.copyWith(
                          color: AppColors.flagged,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      rev.comment,
                      style: AppTextStyles.bodySm
                          .copyWith(color: AppColors.onSurface),
                    ),
                    if (photoBytes != null) ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => showFullScreenPhoto(
                          context,
                          photoBytes,
                          '${rev.authorName} • ${rev.mosqueName}',
                        ),
                        child: ClipRRect(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                          child: Image.memory(
                            photoBytes,
                            height: 130,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildReportCard(bool isArabic) {
    return Center(
      child: TextButton.icon(
        onPressed: () => _showReportSheet(isArabic),
        icon: const Icon(Icons.flag_outlined, size: 16, color: AppColors.flagged),
        label: Text(
          isArabic ? 'الإبلاغ عن بيانات خاطئة أو غير دقيقة' : 'Report incorrect info',
          style: AppTextStyles.labelMd.copyWith(
            color: AppColors.flagged,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }

  void _confirmMosque(bool isArabic) {
    final settings = ref.read(settingsProvider);
    if (settings.confirmedMosqueIds.contains(_mosque.id)) {
      showAppToast(
        context,
        isArabic
            ? 'لقد قمت بتأكيد هذا المسجد مسبقاً'
            : 'You have already confirmed this mosque',
        icon: Icons.verified_rounded,
      );
      return;
    }
    _openReviewModal(isArabic, isPositive: true);
  }

  void _openReviewModal(bool isArabic, {required bool isPositive}) {
    final settings = ref.read(settingsProvider);
    if (!settings.isProfileRegistered) {
      showAppToast(
        context,
        isArabic
            ? 'يرجى تسجيل بياناتك (الاسم، الهاتف، البريد) أولاً للمساهمة'
            : 'Please register your profile first to submit reviews',
        icon: Icons.lock_outline,
      );
      context.push('/profile');
      return;
    }

    final commentCtrl = TextEditingController();
    int rating = isPositive ? 5 : 2;
    String? photoBase64;
    bool showPhotoError = false;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
                top: AppSpacing.lg,
                left: AppSpacing.lg,
                right: AppSpacing.lg,
              ),
              decoration: const BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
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
                              ? Icons.thumb_up_alt_rounded
                              : Icons.thumb_down_alt_rounded,
                          color: isPositive
                              ? AppColors.verified
                              : AppColors.flagged,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isPositive
                                ? (isArabic
                                    ? 'تقييم إيجابي وتأكيد المسجد'
                                    : 'Positive Review & Confirm')
                                : (isArabic
                                    ? 'تقييم سلبي أو ملاحظة على المسجد'
                                    : 'Negative Review / Issue'),
                            style: AppTextStyles.headlineSm,
                          ),
                        ),
                      ],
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
                              size: 28,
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
                    const SizedBox(height: AppSpacing.md),

                    TextField(
                      controller: commentCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: isArabic
                            ? 'اكتب تعليقك أو تجربتك في المسجد *'
                            : 'Write your review comment *',
                        hintText: isPositive
                            ? (isArabic
                                ? 'مثال: المسجد نظيف ومكيف ومصلى السيدات متاح...'
                                : 'Clean mosque, AC works...')
                            : (isArabic
                                ? 'مثال: دورات المياه مغلقة أو مواقيت الإقامة مختلفة...'
                                : 'Describe the issue...'),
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
                                final comment = commentCtrl.text.trim();
                                final hasPhoto =
                                    decodePhotoBase64(photoBase64) != null;
                                if (!hasPhoto) {
                                  setSheetState(() => showPhotoError = true);
                                  return;
                                }
                                if (comment.isEmpty) {
                                  showAppToast(
                                    context,
                                    isArabic
                                        ? 'يرجى كتابة تعليق التقييم'
                                        : 'Please write a comment',
                                  );
                                  return;
                                }
                                setSheetState(() => isSubmitting = true);
                                try {
                                  await ref
                                      .read(communityProvider.notifier)
                                      .submitReview(
                                        mosque: _mosque,
                                        isPositive: isPositive,
                                        rating: rating,
                                        comment: comment,
                                        photoBase64: photoBase64!,
                                      );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    showAppToast(
                                      this.context,
                                      isPositive
                                          ? (isArabic
                                              ? 'جزاك الله خيراً! تم نشر تقييمك الإيجابي وصورتك (+10 نقاط)'
                                              : 'Positive review published! (+10 pts)')
                                          : (isArabic
                                              ? 'شكراً لك! تم إرسال الملاحظة مع الصورة للمراجعة (+5 نقاط)'
                                              : 'Negative review submitted with photo (+5 pts)'),
                                      icon: Icons.check_circle_rounded,
                                    );
                                  }
                                } catch (_) {
                                  setSheetState(() => isSubmitting = false);
                                  if (mounted) {
                                    showAppToast(
                                      this.context,
                                      isArabic
                                          ? 'تعذر الإرسال، تحقق من الإنترنت'
                                          : 'Failed to submit, check connection',
                                    );
                                  }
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
                                        ? 'نشر التقييم الإيجابي (+10 نقاط)'
                                        : 'Publish Positive Review')
                                    : (isArabic
                                        ? 'إرسال التقييم السلبي (+5 نقاط)'
                                        : 'Submit Negative Review'),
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

  void _showSuggestEditSheet(bool isArabic) {
    final settings = ref.read(settingsProvider);
    if (!settings.isProfileRegistered) {
      showAppToast(
        context,
        isArabic
            ? 'يرجى تسجيل بياناتك أولاً لاقتراح تعديلات'
            : 'Please register in the Community tab first to suggest edits',
        icon: Icons.lock_outline,
      );
      context.push('/profile');
      return;
    }
    final noteController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.xl,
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
                isArabic ? 'اقتراح تعديل بيانات المسجد' : 'Suggest an Edit',
                style: AppTextStyles.headlineSm,
              ),
              const SizedBox(height: 4),
              Text(
                isArabic
                    ? 'أدخل التعديلات المقترحة (مثل تعديل مواقيت الإقامة أو إضافة مرافق)'
                    : 'Enter the proposed updates (e.g. iqama times, facilities)',
                style: AppTextStyles.bodySm.copyWith(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: noteController,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: isArabic ? 'اكتب ملاحظاتك هنا بالتفصيل...' : 'Write notes here...',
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
                  onPressed: () async {
                    final note = noteController.text.trim();
                    if (note.isEmpty) {
                      showAppToast(
                        context,
                        isArabic ? 'يرجى كتابة التعديل المقترح' : 'Please write your suggestion',
                      );
                      return;
                    }
                    try {
                      await FirestoreMosqueDataSource.submitEditSuggestion(
                        mosque: _mosque,
                        authorName: settings.contributorName,
                        note: note,
                      );
                    } catch (_) {}
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      showAppToast(
                        context,
                        isArabic
                            ? 'شكراً لك! تم حفظ مقترحك وإرساله لمراجعة المجتمع'
                            : 'Thank you! Edit suggestion saved for review',
                        icon: Icons.check_circle_outline,
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                  ),
                  child: Text(isArabic ? 'إرسال المقترح' : 'Submit Suggestion'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showReportSheet(bool isArabic) {
    final settings = ref.read(settingsProvider);
    if (!settings.isProfileRegistered) {
      showAppToast(
        context,
        isArabic
            ? 'يرجى تسجيل بياناتك أولاً لتقديم البلاغات'
            : 'Please register in the Community tab first to report',
        icon: Icons.lock_outline,
      );
      context.push('/profile');
      return;
    }
    int selectedReason = 0;
    final reasons = [
      isArabic ? 'المسجد مغلق نهائياً أو غير موجود' : 'Mosque is closed permanently or does not exist',
      isArabic ? 'مواقيت الإقامة غير صحيحة' : 'Iqama times are inaccurate',
      isArabic ? 'الموقع الجغرافي على الخريطة غير دقيق' : 'Map location is inaccurate',
      isArabic ? 'المرافق المذكورة غير متوفرة' : 'Listed facilities are unavailable',
      isArabic ? 'سبب آخر' : 'Other reason',
    ];
    final detailsCtrl = TextEditingController();
    String? photoBase64;
    bool showPhotoError = false;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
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
                        const Icon(Icons.warning_amber_rounded, color: AppColors.flagged),
                        const SizedBox(width: 8),
                        Text(
                          isArabic ? 'إبلاغ بصورة عن المسجد' : 'Report Mosque with Photo',
                          style: AppTextStyles.headlineSm,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ...List.generate(reasons.length, (i) {
                      final isSelected = selectedReason == i;
                      return InkWell(
                        onTap: () => setSheetState(() => selectedReason = i),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Icon(
                                isSelected
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off,
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.outlineVariant,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(reasons[i], style: AppTextStyles.bodyMd),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: AppSpacing.sm),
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
                      controller: detailsCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: isArabic ? 'تفاصيل البلاغ (اختياري)...' : 'Details...',
                        filled: true,
                        fillColor: AppColors.surfaceContainer,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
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
                                setSheetState(() => isSubmitting = true);
                                try {
                                  final note = detailsCtrl.text.trim().isNotEmpty
                                      ? detailsCtrl.text.trim()
                                      : reasons[selectedReason];
                                  await ref.read(communityProvider.notifier).submitReview(
                                        mosque: _mosque,
                                        isPositive: false,
                                        rating: 1,
                                        comment: note,
                                        reason: reasons[selectedReason],
                                        photoBase64: photoBase64!,
                                      );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    showAppToast(
                                      this.context,
                                      isArabic
                                          ? 'تم استلام بلاغك بالصورة وسيقوم المشرفون بمراجعته'
                                          : 'Report with photo received for review',
                                      icon: Icons.check_circle_outline,
                                    );
                                  }
                                } catch (_) {
                                  setSheetState(() => isSubmitting = false);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.flagged,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                        ),
                        child: isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : Text(isArabic ? 'تأكيد إرسال البلاغ بالصورة' : 'Confirm Report'),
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
}
