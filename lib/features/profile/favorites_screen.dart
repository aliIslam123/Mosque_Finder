// lib/features/profile/favorites_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../data/datasources/local/mock_mosque_datasource.dart';
import '../../data/models/settings_model.dart';
import '../../shared/widgets/empty_state_widget.dart';
import '../mosques/providers/mosques_provider.dart';
import '../nearby/widgets/mosque_list_card.dart';
import '../settings/providers/settings_provider.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isArabic = settings.language == AppLanguage.arabic;
    final allMosques = ref.watch(mosquesStreamProvider).valueOrNull ??
        MockMosqueDataSource.getAll();

    final favMosques = allMosques
        .where((m) => settings.favoriteMosqueIds.contains(m.id))
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceLowest,
        foregroundColor: AppColors.onSurface,
        elevation: 0,
        title: Text(
          isArabic ? 'المساجد المحفوظة' : 'Saved Mosques',
          style: AppTextStyles.headlineSm,
        ),
      ),
      body: favMosques.isEmpty
          ? EmptyStateWidget(
              icon: Icons.bookmark_border_rounded,
              title: isArabic ? 'لا توجد مساجد محفوظة بعد' : 'No saved mosques yet',
              message: isArabic
                  ? 'اضغط على أيقونة الحفظ داخل صفحة أي مسجد لإضافته هنا والوصول إليه بسرعة'
                  : 'Tap the bookmark icon inside any mosque page to save it here',
              actionLabel: isArabic ? 'استكشاف المساجد' : 'Browse Mosques',
              onAction: () => context.go('/nearby'),
            )
          : ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: favMosques.length,
              itemBuilder: (context, index) {
                return MosqueListCard(
                  mosque: favMosques[index],
                );
              },
            ),
    );
  }
}
