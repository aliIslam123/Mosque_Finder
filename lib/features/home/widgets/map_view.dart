// lib/features/home/widgets/map_view.dart
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/services/location_service.dart';
import '../../../data/models/mosque_model.dart';
import '../../../data/models/settings_model.dart';
import '../../../shared/widgets/toast_widget.dart';
import '../../mosques/providers/mosques_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/home_provider.dart';

class MapView extends ConsumerStatefulWidget {
  const MapView({super.key});

  @override
  ConsumerState<MapView> createState() => _MapViewState();
}

class _MapViewState extends ConsumerState<MapView>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  late AnimationController _pulseCtrl;
  int _tileStyleIndex = 0;
  bool _centeredOnceOnGps = false;

  static const _tileUrls = [
    'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _recenterToUser(
    LatLng center,
    bool isArabic,
    LocationResult? locResult,
  ) async {
    if (locResult?.needsGpsEnabled == true) {
      await LocationService.openLocationSettings();
    } else if (locResult?.status == LocationStatus.permissionDeniedForever) {
      await LocationService.openAppSettings();
    }
    ref.invalidate(locationResultProvider);
    ref.invalidate(userLocationProvider);
    ref.invalidate(osmMosquesProvider);
    _centeredOnceOnGps = false;
    _mapController.move(center, 15.5);
    if (!mounted) return;
    showAppToast(
      context,
      isArabic
          ? 'جاري تحديد موقعك الحالي وتحديث المساجد...'
          : 'Locating your GPS & refreshing mosques...',
      icon: Icons.my_location,
    );
  }

  @override
  Widget build(BuildContext context) {
    final homeState = ref.watch(homeProvider);
    final settings = ref.watch(settingsProvider);
    final locResult = ref.watch(locationResultProvider).valueOrNull;
    final userPos = ref.watch(userLocationProvider).valueOrNull;
    final isArabic = settings.language == AppLanguage.arabic;

    final userLatLng = userPos != null
        ? LatLng(userPos.latitude, userPos.longitude)
        : const LatLng(29.9600, 31.2500);

    // Automatically move map once when real GPS arrives
    if (userPos != null && !_centeredOnceOnGps) {
      _centeredOnceOnGps = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mapController.move(userLatLng, 15.5);
        }
      });
    }

    final allDisplayMosques = ref.watch(combinedMosquesProvider);

    return Stack(
      children: [
        // ── Real Interactive Map (OpenStreetMap / CartoDB) ─────────────
        Positioned.fill(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: userLatLng,
              initialZoom: 15.2,
              minZoom: 4,
              maxZoom: 19,
            ),
            children: [
              TileLayer(
                urlTemplate: _tileUrls[_tileStyleIndex],
                userAgentPackageName: 'com.example.mosque_finder',
              ),

              // Exploration Radius Circle in real meters
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: userLatLng,
                    radius: homeState.radiusMeters,
                    useRadiusInMeter: true,
                    color: AppColors.primary.withAlpha(22),
                    borderColor: AppColors.primary.withAlpha(140),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),

              // Real Mosque Markers + User GPS Pin
              MarkerLayer(
                markers: [
                  // User live GPS location marker
                  Marker(
                    point: userLatLng,
                    width: 44,
                    height: 44,
                    child: _UserGpsPin(controller: _pulseCtrl),
                  ),

                  // All Mosques (distinct colors for Map vs App-Added)
                  ...allDisplayMosques.map((mosque) {
                    final isSelected =
                        homeState.selectedMosque?.id == mosque.id;
                    return Marker(
                      point: LatLng(mosque.latitude, mosque.longitude),
                      width: isSelected ? 150 : 120,
                      height: isSelected ? 74 : 62,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () {
                          ref.read(homeProvider.notifier).selectMosque(mosque);
                        },
                        child: _MapMosquePin(
                          mosque: mosque,
                          isSelected: isSelected,
                          isArabic: isArabic,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),
        ),

        // ── Floating Left Controls (Recenter GPS + Map Style) ─────────
        Positioned(
          top: AppSpacing.appBarHeight + AppSpacing.md + 10,
          left: AppSpacing.md,
          child: Column(
            children: [
              _MapFab(
                icon: Icons.my_location,
                color: AppColors.primary,
                onTap: () => _recenterToUser(userLatLng, isArabic, locResult),
              ),
              const SizedBox(height: AppSpacing.sm),
              _MapFab(
                icon: Icons.layers_outlined,
                onTap: () {
                  setState(() {
                    _tileStyleIndex = (_tileStyleIndex + 1) % _tileUrls.length;
                  });
                  final labels = isArabic
                      ? ['خريطة أنيقة', 'خريطة الشوارع التفصيلية', 'الخريطة الليلية']
                      : ['Voyager Map', 'OSM Streets', 'Dark Map'];
                  showAppToast(context, labels[_tileStyleIndex]);
                },
              ),
            ],
          ),
        ),

        // ── Add Mosque Button ──────────────────────────────────────────
        Positioned(
          top: AppSpacing.appBarHeight + AppSpacing.md + 10,
          right: AppSpacing.md,
          child: _AddMosqueButton(
            label: isArabic ? 'إضافة مسجد' : 'Add Mosque',
            onTap: () => context.push('/add-mosque'),
          ),
        ),

        // ── Top Control Bar (Radius + Qibla) ───────────────────────────
        Positioned(
          top: AppSpacing.appBarHeight +
              AppSpacing.md +
              10 +
              44 +
              AppSpacing.sm +
              44 +
              AppSpacing.md,
          left: AppSpacing.md,
          right: AppSpacing.md,
          child: _MapTopBar(isArabic: isArabic),
        ),

        if (locResult != null &&
            (locResult.needsGpsEnabled || locResult.needsPermission))
          Positioned(
            top: AppSpacing.appBarHeight +
                AppSpacing.md +
                10 +
                44 +
                AppSpacing.sm +
                44 +
                AppSpacing.md +
                96,
            left: AppSpacing.md,
            right: AppSpacing.md,
            child: Center(
              child: GestureDetector(
                onTap: () => _recenterToUser(userLatLng, isArabic, locResult),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.error,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.error.withAlpha(60),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_off_rounded,
                          size: 16, color: Colors.white),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          locResult.needsGpsEnabled
                              ? (isArabic
                                  ? 'خدمة الموقع مغلقة — اضغط لتفعيل GPS'
                                  : 'GPS is off — Tap to enable')
                              : (isArabic
                                  ? 'صلاحية الموقع مرفوضة — اضغط للتفعيل'
                                  : 'Location denied — Tap to grant'),
                          style: AppTextStyles.labelSm.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // ── Distinct Color Legend Pill ─────────────────────────────────
        Positioned(
          top: AppSpacing.appBarHeight +
              AppSpacing.md +
              10 +
              44 +
              AppSpacing.sm +
              44 +
              AppSpacing.md +
              54,
          left: AppSpacing.md,
          right: AppSpacing.md,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest.withAlpha(235),
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.onSurface.withAlpha(18),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _LegendDot(
                    color: const Color(0xFF1D6FE8),
                    label: isArabic ? 'مساجد الخريطة' : 'Map Mosques',
                  ),
                  const SizedBox(width: 10),
                  _LegendDot(
                    color: AppColors.primary,
                    label: isArabic ? 'مضافة بالتطبيق' : 'App Added',
                  ),
                  const SizedBox(width: 10),
                  _LegendDot(
                    color: AppColors.unverified,
                    label: isArabic ? 'قيد التحقق' : 'Pending',
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTextStyles.labelSm.copyWith(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: AppColors.onSurface,
          ),
        ),
      ],
    );
  }
}

class _UserGpsPin extends StatelessWidget {
  final AnimationController controller;

  const _UserGpsPin({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final scale = 0.7 + (controller.value * 0.6);
        final alpha = ((1.0 - controller.value) * 110).toInt();
        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: scale,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1D6FE8).withAlpha(alpha),
                ),
              ),
            ),
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1D6FE8),
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(45),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MapMosquePin extends StatelessWidget {
  final MosqueModel mosque;
  final bool isSelected;
  final bool isArabic;

  const _MapMosquePin({
    required this.mosque,
    required this.isSelected,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    // Distinct colors:
    // Blue (#1D6FE8) = Existing real-world Map Mosque (OSM / Google)
    // Emerald Green = App-Added Verified Mosque
    // Amber = App-Added Unverified Mosque
    // Red = Flagged Mosque
    final Color pinColor;
    if (mosque.source == MosqueSource.mapPlace) {
      pinColor = const Color(0xFF1D6FE8);
    } else {
      pinColor = switch (mosque.status) {
        MosqueStatus.verified => AppColors.primary,
        MosqueStatus.unverified => AppColors.unverified,
        MosqueStatus.flagged => AppColors.flagged,
      };
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: isSelected ? pinColor : Colors.white.withAlpha(240),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: pinColor.withAlpha(120), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(30),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Text(
            isArabic ? mosque.nameAr : mosque.nameEn,
            style: AppTextStyles.labelSm.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : AppColors.onSurface,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 3),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: isSelected ? 36 : 30,
          height: isSelected ? 36 : 30,
          decoration: BoxDecoration(
            color: pinColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white,
              width: isSelected ? 2.5 : 2,
            ),
            boxShadow: [
              BoxShadow(
                color: pinColor.withAlpha(100),
                blurRadius: isSelected ? 10 : 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            mosque.source == MosqueSource.mapPlace
                ? Icons.mosque_outlined
                : Icons.mosque_rounded,
            color: Colors.white,
            size: isSelected ? 19 : 16,
          ),
        ),
      ],
    );
  }
}

class _MapFab extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final VoidCallback onTap;

  const _MapFab({
    required this.icon,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.surfaceLowest,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.onSurface.withAlpha(25),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: color ?? AppColors.onSurface,
          size: 22,
        ),
      ),
    );
  }
}

class _AddMosqueButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _AddMosqueButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withAlpha(80),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add_location_alt, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.labelMd.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapTopBar extends ConsumerWidget {
  final bool isArabic;

  const _MapTopBar({required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeState = ref.watch(homeProvider);
    final radii = [200.0, 400.0, 800.0];

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 4,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest.withAlpha(242),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        boxShadow: [
          BoxShadow(
            color: AppColors.onSurface.withAlpha(20),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.mosque, color: Colors.white, size: 17),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              isArabic ? 'مستكشف' : 'Explorer',
              style: AppTextStyles.labelMd.copyWith(fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: radii.map((r) {
                final active = homeState.radiusMeters == r;
                return GestureDetector(
                  onTap: () => ref.read(homeProvider.notifier).setRadius(r),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: active ? AppColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                    ),
                    child: Text(
                      isArabic ? '${r.toInt()} م' : '${r.toInt()}m',
                      style: AppTextStyles.labelSm.copyWith(
                        color:
                            active ? Colors.white : AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => context.go('/qibla'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primaryMuted,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.explore_outlined,
                      size: 14, color: AppColors.primary),
                  const SizedBox(width: 4),
                  Text(
                    isArabic ? 'القبلة' : 'Qibla',
                    style: AppTextStyles.labelSm.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
