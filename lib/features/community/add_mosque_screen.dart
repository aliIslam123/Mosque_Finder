// lib/features/community/add_mosque_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../core/services/firebase_service.dart';
import '../../data/models/mosque_model.dart';
import '../../data/models/settings_model.dart';
import '../../shared/widgets/photo_picker_field.dart';
import '../../shared/widgets/toast_widget.dart';
import '../settings/providers/settings_provider.dart';
import 'providers/community_provider.dart';

class AddMosqueScreen extends ConsumerStatefulWidget {
  const AddMosqueScreen({super.key});

  @override
  ConsumerState<AddMosqueScreen> createState() => _AddMosqueScreenState();
}

class _AddMosqueScreenState extends ConsumerState<AddMosqueScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameArCtrl = TextEditingController();
  final _nameEnCtrl = TextEditingController();
  final _neighborhoodCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  bool _hasWomenArea = false;
  bool _hasWudu = true;
  bool _hasParking = false;
  bool _hasWheelchair = false;
  bool _hasAc = true;

  double _lat = 29.9600;
  double _lng = 31.2500;
  bool _hasLiveGps = false;
  bool _loadingGps = false;

  String? _photoBase64;
  bool _showPhotoError = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _fetchGps();
  }

  @override
  void dispose() {
    _nameArCtrl.dispose();
    _nameEnCtrl.dispose();
    _neighborhoodCtrl.dispose();
    _addressCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchGps() async {
    setState(() => _loadingGps = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 6),
          ),
        );
        if (mounted) {
          setState(() {
            _lat = pos.latitude;
            _lng = pos.longitude;
            _hasLiveGps = true;
          });
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingGps = false);
    }
  }

  Future<void> _submit(bool isArabic) async {
    final formValid = _formKey.currentState?.validate() ?? false;
    final hasPhoto = decodePhotoBase64(_photoBase64) != null;

    setState(() => _showPhotoError = !hasPhoto);
    if (!formValid || !hasPhoto) {
      showAppToast(
        context,
        !hasPhoto
            ? (isArabic
                ? 'إرفاق صورة حقيقية للمسجد إجباري'
                : 'Attaching a mosque photo is mandatory')
            : (isArabic
                ? 'يرجى استكمال الحقول المطلوبة'
                : 'Please fill required fields'),
        icon: Icons.warning_amber_rounded,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final uid = await FirebaseService.ensureUid() ?? 'local_user';
      final settings = ref.read(settingsProvider);
      final id = 'mosque_${DateTime.now().millisecondsSinceEpoch}';
      final mosque = MosqueModel(
        id: id,
        nameAr: _nameArCtrl.text.trim(),
        nameEn: _nameEnCtrl.text.trim().isNotEmpty
            ? _nameEnCtrl.text.trim()
            : _nameArCtrl.text.trim(),
        neighborhood: _neighborhoodCtrl.text.trim().isNotEmpty
            ? _neighborhoodCtrl.text.trim()
            : _addressCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        distance: 50,
        latitude: _lat,
        longitude: _lng,
        status: MosqueStatus.unverified,
        facilities: MosqueFacilities(
          womenPrayerArea: _hasWomenArea,
          wuduFacilities: _hasWudu,
          parking: _hasParking,
          wheelchairAccess: _hasWheelchair,
          airConditioning: _hasAc,
        ),
        prayerTimes: const PrayerTimes(
          fajr: '٤:٥٢ ص',
          sunrise: '٦:١٠ ص',
          dhuhr: '١٢:٠٤ م',
          asr: '٣:٢٨ م',
          maghrib: '٦:٠١ م',
          isha: '٧:١٩ م',
        ),
        iqamaTimes: const IqamaTimes(
          fajr: '٥:٠٥ ص',
          dhuhr: '١٢:٥٠ م',
          asr: '٣:٤٥ م',
          maghrib: '٦:٠٥ م',
          isha: '٧:٣٠ م',
        ),
        description: _descCtrl.text.trim().isNotEmpty
            ? _descCtrl.text.trim()
            : null,
        communityConfirmations: 1,
        photoBase64: _photoBase64,
        addedByUid: uid,
        addedByName: settings.contributorName,
        createdAt: DateTime.now(),
      );

      await ref.read(communityProvider.notifier).submitAddMosque(mosque);

      if (mounted) {
        showAppToast(
          context,
          isArabic
              ? 'جزاك الله خيراً! تم نشر المسجد للجميع (+15 نقطة)'
              : 'Mosque published for everyone! (+15 pts)',
          icon: Icons.check_circle_rounded,
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          isArabic
              ? 'تعذر حفظ المسجد، تأكد من الاتصال بالإنترنت'
              : 'Could not save mosque, check connection',
          icon: Icons.error_outline,
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final isArabic = settings.language == AppLanguage.arabic;

    if (!settings.isProfileRegistered) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(isArabic ? 'إضافة مسجد جديد' : 'Add New Mosque'),
          backgroundColor: AppColors.surfaceLowest,
          foregroundColor: AppColors.onSurface,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline_rounded,
                    size: 56, color: AppColors.primary),
                const SizedBox(height: AppSpacing.md),
                Text(
                  isArabic
                      ? 'يجب تسجيل بياناتك أولاً (الاسم، الهاتف، البريد) لإضافة مسجد'
                      : 'Please register your profile first to add a mosque',
                  style: AppTextStyles.headlineSm,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                ElevatedButton(
                  onPressed: () {
                    context.pop();
                    context.go('/community');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(isArabic ? 'الانتقال للتسجيل' : 'Go to Register'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceLowest,
        foregroundColor: AppColors.onSurface,
        elevation: 0,
        title: Text(
          isArabic ? 'إضافة مسجد أو مصلى جديد' : 'Add New Mosque',
          style: AppTextStyles.headlineSm,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            // Mandatory Photo Section
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: AppSpacing.cardRadius,
                border:
                    Border.all(color: AppColors.outlineVariant.withAlpha(80)),
              ),
              child: PhotoPickerField(
                photoBase64: _photoBase64,
                showError: _showPhotoError,
                isArabic: isArabic,
                onPhotoChanged: (b64) {
                  setState(() {
                    _photoBase64 = b64;
                    if (b64 != null) _showPhotoError = false;
                  });
                },
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Mosque Details Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: AppSpacing.cardRadius,
                border:
                    Border.all(color: AppColors.outlineVariant.withAlpha(80)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic ? 'البيانات الأساسية' : 'Basic Information',
                    style: AppTextStyles.labelLg
                        .copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _nameArCtrl,
                    decoration: InputDecoration(
                      labelText: isArabic
                          ? 'اسم المسجد أو المصلى (بالعربية) *'
                          : 'Mosque Name (Arabic) *',
                      hintText: isArabic
                          ? 'مثال: مسجد عباد الرحمن'
                          : 'e.g. Ibad Al-Rahman Mosque',
                      filled: true,
                      fillColor: AppColors.surfaceContainer,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().length < 3) {
                        return isArabic
                            ? 'أدخل اسم المسجد (3 أحرف على الأقل)'
                            : 'Enter mosque name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _neighborhoodCtrl,
                    decoration: InputDecoration(
                      labelText: isArabic ? 'الحي / المنطقة *' : 'Neighborhood *',
                      hintText: isArabic ? 'مثال: المعادي' : 'e.g. Maadi',
                      filled: true,
                      fillColor: AppColors.surfaceContainer,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return isArabic
                            ? 'يرجى كتابة اسم الحي'
                            : 'Enter neighborhood';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _addressCtrl,
                    decoration: InputDecoration(
                      labelText:
                          isArabic ? 'العنوان التفصيلي *' : 'Detailed Address *',
                      hintText: isArabic
                          ? 'مثال: شارع ٩ بجوار محطة المترو'
                          : 'Street & landmark',
                      filled: true,
                      fillColor: AppColors.surfaceContainer,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().length < 4) {
                        return isArabic
                            ? 'أدخل العنوان التفصيلي'
                            : 'Enter address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: isArabic
                          ? 'وصف إضافي (اختياري)'
                          : 'Description (Optional)',
                      filled: true,
                      fillColor: AppColors.surfaceContainer,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // GPS Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: AppSpacing.cardRadius,
                border:
                    Border.all(color: AppColors.outlineVariant.withAlpha(80)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _hasLiveGps
                          ? AppColors.verifiedBg
                          : AppColors.primaryMuted,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.my_location_rounded,
                      color:
                          _hasLiveGps ? AppColors.verified : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isArabic
                              ? (_hasLiveGps
                                  ? 'تم التقاط موقعك الحالي عبر GPS'
                                  : 'الموقع الجغرافي للمسجد')
                              : (_hasLiveGps
                                  ? 'Live GPS Location Captured'
                                  : 'Mosque GPS Coordinates'),
                          style: AppTextStyles.labelMd
                              .copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${_lat.toStringAsFixed(4)}, ${_lng.toStringAsFixed(4)}',
                          style: AppTextStyles.bodySm.copyWith(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _loadingGps ? null : _fetchGps,
                    icon: _loadingGps
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh, size: 16),
                    label: Text(isArabic ? 'تحديث GPS' : 'Refresh'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Facilities Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: AppSpacing.cardRadius,
                border:
                    Border.all(color: AppColors.outlineVariant.withAlpha(80)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic ? 'المرافق المتوفرة' : 'Available Facilities',
                    style: AppTextStyles.labelLg
                        .copyWith(fontWeight: FontWeight.bold),
                  ),
                  CheckboxListTile(
                    value: _hasWomenArea,
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    title: Text(isArabic
                        ? 'مصلى للسيدات'
                        : "Women's Prayer Area"),
                    onChanged: (v) =>
                        setState(() => _hasWomenArea = v ?? false),
                  ),
                  CheckboxListTile(
                    value: _hasWudu,
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                        isArabic ? 'أماكن وضوء مهيأة' : 'Wudu Facilities'),
                    onChanged: (v) => setState(() => _hasWudu = v ?? true),
                  ),
                  CheckboxListTile(
                    value: _hasAc,
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    title: Text(isArabic ? 'تكييف هواء' : 'Air Conditioning'),
                    onChanged: (v) => setState(() => _hasAc = v ?? false),
                  ),
                  CheckboxListTile(
                    value: _hasWheelchair,
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    title: Text(isArabic
                        ? 'ممر لذوي الاحتياجات الخاصة'
                        : 'Wheelchair Access'),
                    onChanged: (v) =>
                        setState(() => _hasWheelchair = v ?? false),
                  ),
                  CheckboxListTile(
                    value: _hasParking,
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                        isArabic ? 'موقف سيارات قريب' : 'Parking Available'),
                    onChanged: (v) => setState(() => _hasParking = v ?? false),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : () => _submit(isArabic),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.publish_rounded),
                label: Text(
                  isArabic
                      ? 'نشر المسجد في قاعدة البيانات (+15 نقطة)'
                      : 'Publish Mosque (+15 pts)',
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
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }
}
