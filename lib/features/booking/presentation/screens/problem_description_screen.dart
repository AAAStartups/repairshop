import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_step_indicator.dart';
import '../controllers/booking_flow_controller.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

class ProblemDescriptionScreen extends ConsumerStatefulWidget {
  const ProblemDescriptionScreen({super.key});

  @override
  ConsumerState<ProblemDescriptionScreen> createState() => _ProblemDescriptionScreenState();
}

class _ProblemDescriptionScreenState extends ConsumerState<ProblemDescriptionScreen> {
  final _controller = TextEditingController();
  final List<String> _photos = [];
  final Set<String> _selectedZones = {};
  bool _isUploadingPhoto = false;

  static const List<Map<String, dynamic>> _hardwareZones = [
    {'id': 'Front Display', 'icon': Icons.smartphone_rounded},
    {'id': 'Rear Glass', 'icon': Icons.flip_to_back_rounded},
    {'id': 'Camera Module', 'icon': Icons.camera_alt_outlined},
    {'id': 'USB-C Port', 'icon': Icons.usb_rounded},
    {'id': 'Side Frame', 'icon': Icons.tablet_android_rounded},
    {'id': 'Speaker / Mic', 'icon': Icons.graphic_eq_rounded},
  ];

  static const List<Map<String, dynamic>> _quickTips = [
    {'icon': Icons.smartphone_rounded, 'text': 'Screen cracked after drop'},
    {'icon': Icons.battery_alert_rounded, 'text': 'Battery draining abnormally fast'},
    {'icon': Icons.water_drop_rounded, 'text': 'Accidental liquid spill / water'},
    {'icon': Icons.power_rounded, 'text': 'Loose cable or slow charge'},
    {'icon': Icons.volume_off_rounded, 'text': 'Earpiece volume is extremely low'},
    {'icon': Icons.photo_camera_rounded, 'text': 'Back camera focus shaking / blurry'},
  ];

  Future<void> _pickAndUploadPhoto() async {
    // Uploads require an authenticated session; prompt login first.
    if (!ref.read(authProvider).isAuthenticated) {
      await context.push('/auth/login');
      if (!mounted) return;
      if (!ref.read(authProvider).isAuthenticated) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please sign in to upload diagnostic photos.'),
            backgroundColor: AppColors.primary,
          ),
        );
        return;
      }
    }
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 80,
      );

      if (image == null) return;
      setState(() => _isUploadingPhoto = true);

      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      final fileName = image.name.isNotEmpty
          ? image.name
          : 'diagnostic_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final client = ref.read(apiClientProvider);
      final res = await client.post(
        ApiEndpoints.storageUpload,
        data: {
          'fileName': fileName,
          'fileData': base64Image,
          'contentType': image.mimeType ?? 'image/jpeg',
        },
      );

      if (res.statusCode == 200 && res.data['success'] == true) {
        final publicUrl = res.data['url'] as String;
        setState(() => _photos.add(publicUrl));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Diagnostic photo uploaded to cloud storage.'),
              backgroundColor: AppColors.primary,
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.data?['message']?.toString() ?? 'Photo upload failed. Please retry.'),
              backgroundColor: context.qfErrorText,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to upload diagnostic photo. Please retry.'),
            backgroundColor: context.qfErrorText,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final draft = ref.read(bookingFlowProvider);
    if (draft.problemDescription != null) {
      _controller.text = draft.problemDescription!;
    }
    if (draft.issuePhotoPaths.isNotEmpty) {
      _photos.addAll(draft.issuePhotoPaths);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: const QFAppBar(
        title: 'Describe Symptoms',
        subtitle: 'Help the assigned technician prepare exact parts',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const QFStepIndicator(
              currentStep: 4,
              totalSteps: 7,
              title: 'Diagnostic Notes',
              subtitle: 'Symptoms & Photos',
            ),

            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 760,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    // Interactive Hardware Zone Selector Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.qfCard,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: context.qfBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    'Affected Hardware Zones',
                                    style: AppTypography.subtitle(dark: context.qfIsDark).copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                '${_selectedZones.length} TAGGED',
                                style: AppTypography.mono(
                                  dark: context.qfIsDark,
                                  color: _selectedZones.isNotEmpty
                                      ? context.qfAccentText
                                      : context.qfTextSecondary,
                                  size: 10,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _hardwareZones.map((z) {
                              final label = z['id'] as String;
                              final icon = z['icon'] as IconData;
                              final active = _selectedZones.contains(label);
                              return QFPressable(
                                onTap: () {
                                  setState(() {
                                    if (active) {
                                      _selectedZones.remove(label);
                                    } else {
                                      _selectedZones.add(label);
                                      if (!_controller.text.contains(label)) {
                                        _controller.text = _controller.text.isEmpty
                                            ? 'Issue on $label'
                                            : '${_controller.text}, $label';
                                      }
                                    }
                                  });
                                },
                                selected: active,
                                semanticLabel: '$label zone, ${active ? 'tagged' : 'not tagged'}',
                                excludeChildSemantics: true,
                                child: Container(
                                  constraints: const BoxConstraints(minHeight: 48),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: active ? context.qfPrimaryCtaBg : context.qfSubtle,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: active ? AppColors.accent : context.qfBorder,
                                      width: active ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        icon,
                                        size: 16,
                                        color: active ? AppColors.accent : context.qfTextPrimary,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        label,
                                        style: TextStyle(
                                          fontFamily: 'SpaceGrotesk',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: active
                                              ? context.qfPrimaryCtaFg
                                              : context.qfTextPrimary,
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
                    ),

                    const SizedBox(height: 14),

                    // Symptoms & Notes Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: context.qfCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: context.qfBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Row(
                              children: [
                                ExcludeSemantics(
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(Icons.bolt_rounded, size: 16, color: context.qfBrandHighlight),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Common Symptoms (Tap to add)',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: context.qfTextPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _quickTips.map((tip) {
                              final text = tip['text'] as String;
                              return QFPressable(
                                onTap: () {
                                  setState(() {
                                    if (_controller.text.isEmpty) {
                                      _controller.text = text;
                                    } else {
                                      _controller.text = '${_controller.text}, $text';
                                    }
                                  });
                                },
                                semanticLabel: 'Add symptom: $text',
                                excludeChildSemantics: true,
                                pressedScale: 0.96,
                                focusBorderRadius: 14,
                                child: Container(
                                  constraints: const BoxConstraints(minHeight: 44),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: context.qfSubtle,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: context.qfBorder),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(tip['icon'] as IconData, size: 16, color: context.qfBrandHighlight),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          text,
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: context.qfTextPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 18),
                          Divider(color: context.qfDivider),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _controller,
                            maxLines: 4,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: context.qfTextPrimary,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Additional Technician Notes (Optional)',
                              floatingLabelBehavior: FloatingLabelBehavior.always,
                              hintText: 'e.g. Phone touched water yesterday, now speaker is cracking...',
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Photos Upload Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: context.qfCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: context.qfBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    'Device Diagnostic Photos',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: context.qfTextPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                'Optional',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.qfTextSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Upload photo of broken glass, dent, or charging port',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: context.qfTextSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ..._photos.asMap().entries.map((entry) {
                                  final index = entry.key;
                                  final url = entry.value;
                                  return Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Semantics(
                                        image: true,
                                        label: 'Diagnostic photo ${index + 1}',
                                        child: Container(
                                          width: 84,
                                          height: 84,
                                          margin: const EdgeInsets.only(right: 12),
                                          decoration: BoxDecoration(
                                            color: context.qfSubtle,
                                            borderRadius: BorderRadius.circular(16),
                                            border: Border.all(color: context.qfBrandHighlight, width: 1.5),
                                            image: url.startsWith('http')
                                                ? DecorationImage(image: NetworkImage(url), fit: BoxFit.cover)
                                                : null,
                                          ),
                                          child: !url.startsWith('http')
                                              ? Center(
                                                  child: Icon(Icons.photo_rounded, color: context.qfBrandHighlight),
                                                )
                                              : null,
                                        ),
                                      ),
                                      Positioned(
                                        top: -6,
                                        right: 4,
                                        child: IconButton(
                                          tooltip: 'Remove photo ${index + 1}',
                                          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                          onPressed: () => setState(() => _photos.removeAt(index)),
                                          icon: Container(
                                            padding: const EdgeInsets.all(5),
                                            decoration: BoxDecoration(
                                              color: AppColors.black.withValues(alpha: 0.78),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                                QFPressable(
                                  onTap: _isUploadingPhoto ? null : _pickAndUploadPhoto,
                                  semanticLabel: _isUploadingPhoto
                                      ? 'Uploading diagnostic photo'
                                      : 'Add diagnostic photo',
                                  excludeChildSemantics: true,
                                  pressedScale: 0.94,
                                  focusBorderRadius: 16,
                                  child: Container(
                                    width: 84,
                                    height: 84,
                                    decoration: BoxDecoration(
                                      color: context.qfSubtle,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: context.qfAccessibleBorder,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: _isUploadingPhoto
                                        ? Center(
                                            child: SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: context.qfBrandHighlight,
                                              ),
                                            ),
                                          )
                                        : Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.add_a_photo_outlined, color: context.qfBrandHighlight, size: 24),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Add Photo',
                                                style: TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: context.qfTextPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            QFFlowBottomBar(
              maxWidth: 760,
              child: QFButton(
                label: 'Continue to Pickup Address',
                suffixIcon: Icons.arrow_forward_rounded,
                onPressed: () {
                  ref.read(bookingFlowProvider.notifier).updateProblemDetails(
                        description: _controller.text,
                        photos: _photos,
                      );
                  context.push('/pickup-address');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
