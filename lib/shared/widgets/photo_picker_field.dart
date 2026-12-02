// lib/shared/widgets/photo_picker_field.dart
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';

Uint8List? decodePhotoBase64(String? base64Str) {
  if (base64Str == null || base64Str.isEmpty) return null;
  // Ignore the tiny 1x1 seed placeholder
  if (base64Str.startsWith('iVBORw0KGgoAAAANSUhEUgAAAAoAAAAKCAY')) return null;
  try {
    return base64Decode(base64Str);
  } catch (_) {
    return null;
  }
}

void showFullScreenPhoto(BuildContext context, Uint8List bytes, String title) {
  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.all(12),
      child: Stack(
        children: [
          InteractiveViewer(
            child: Center(
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.pop(ctx),
            ),
          ),
          Positioned(
            bottom: 12,
            left: 16,
            right: 16,
            child: Text(
              title,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    ),
  );
}

class PhotoPickerField extends StatefulWidget {
  final String? photoBase64;
  final ValueChanged<String?> onPhotoChanged;
  final bool isArabic;
  final bool showError;

  const PhotoPickerField({
    super.key,
    required this.photoBase64,
    required this.onPhotoChanged,
    required this.isArabic,
    this.showError = false,
  });

  @override
  State<PhotoPickerField> createState() => _PhotoPickerFieldState();
}

class _PhotoPickerFieldState extends State<PhotoPickerField> {
  final ImagePicker _picker = ImagePicker();
  bool _isPicking = false;

  Future<void> _pick(ImageSource source) async {
    if (_isPicking) return;
    setState(() => _isPicking = true);
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 55,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        final b64 = base64Encode(bytes);
        widget.onPhotoChanged(b64);
      }
    } catch (_) {
      // Ignore user cancel or permission denial
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final bytes = decodePhotoBase64(widget.photoBase64);
    final hasPhoto = bytes != null;
    final hasError = widget.showError && !hasPhoto;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.camera_alt_rounded,
              size: 16,
              color: hasError ? AppColors.flagged : AppColors.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                isArabic
                    ? 'صورة إثبات حقيقية للمسجد (إجبارية) *'
                    : 'Real Mosque Photo Proof (Mandatory) *',
                style: AppTextStyles.labelMd.copyWith(
                  fontWeight: FontWeight.bold,
                  color: hasError ? AppColors.flagged : AppColors.onSurface,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: hasError
                  ? AppColors.flagged
                  : (hasPhoto
                      ? AppColors.verified
                      : AppColors.outlineVariant.withAlpha(120)),
              width: hasError || hasPhoto ? 1.5 : 1,
            ),
          ),
          child: hasPhoto
              ? Stack(
                  children: [
                    ClipRRect(
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusMd - 1),
                      child: Image.memory(
                        bytes,
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle,
                                color: Colors.greenAccent, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              isArabic ? 'تم إرفاق الصورة' : 'Photo attached',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Row(
                        children: [
                          _SmallPhotoAction(
                            icon: Icons.camera_alt_outlined,
                            label: isArabic ? 'تغيير' : 'Change',
                            onTap: () => _pick(ImageSource.camera),
                          ),
                          const SizedBox(width: 6),
                          _SmallPhotoAction(
                            icon: Icons.delete_outline,
                            label: isArabic ? 'حذف' : 'Remove',
                            onTap: () => widget.onPhotoChanged(null),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    children: [
                      if (_isPicking)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        )
                      else ...[
                        Icon(
                          Icons.add_a_photo_outlined,
                          size: 32,
                          color: hasError
                              ? AppColors.flagged
                              : AppColors.primary,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isArabic
                              ? 'يجب إرفاق صورة واضحة للمسجد أو الملاحظة'
                              : 'Attach a clear photo of the mosque or issue',
                          style: AppTextStyles.bodySm.copyWith(
                            color: hasError
                                ? AppColors.flagged
                                : AppColors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => _pick(ImageSource.camera),
                              icon: const Icon(Icons.camera_alt_rounded,
                                  size: 16),
                              label: Text(
                                isArabic ? 'الكاميرا' : 'Camera',
                                style: const TextStyle(fontSize: 12),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: () => _pick(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_outlined,
                                  size: 16),
                              label: Text(
                                isArabic ? 'المعرض' : 'Gallery',
                                style: const TextStyle(fontSize: 12),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              isArabic
                  ? '⚠️ إرفاق الصورة إجباري لإتمام الإرسال'
                  : '⚠️ Photo attachment is mandatory',
              style: AppTextStyles.bodySm.copyWith(
                color: AppColors.flagged,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }
}

class _SmallPhotoAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SmallPhotoAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withAlpha(170),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 14),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
