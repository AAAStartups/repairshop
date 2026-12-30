import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_step_indicator.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/booking_flow_controller.dart';

class PickupAddressScreen extends ConsumerStatefulWidget {
  const PickupAddressScreen({super.key, this.locate});
  final Future<QuickFixLocationResult> Function()? locate;

  @override
  ConsumerState<PickupAddressScreen> createState() =>
      _PickupAddressScreenState();
}

class _PickupAddressScreenState extends ConsumerState<PickupAddressScreen> {
  final _formKey = GlobalKey<FormState>();
  final _flatCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  String _addressType = 'Home';
  QuickFixLocationResult? _location;
  bool _isLocating = false;
  bool _hasValidationErrors = false;

  static const List<String> _addressTypes = ['Home', 'Work', 'Other'];

  @override
  void initState() {
    super.initState();
    final draft = ref.read(bookingFlowProvider);
    final userLoc = ref.read(userLocationProvider);
    if (draft.flatNo != null) _flatCtrl.text = draft.flatNo!;
    if (draft.streetAddress != null) {
      _streetCtrl.text = draft.streetAddress!;
    } else if (userLoc.street != null && userLoc.street!.isNotEmpty) {
      _streetCtrl.text = userLoc.street!;
    }
    if (draft.landmark != null) _landmarkCtrl.text = draft.landmark!;
    if (draft.city != null && draft.city!.isNotEmpty) {
      _cityCtrl.text = draft.city!;
    } else if (userLoc.city != null && userLoc.city!.isNotEmpty) {
      _cityCtrl.text = userLoc.city!;
    }
    if (draft.pincode != null && draft.pincode!.isNotEmpty) {
      _pincodeCtrl.text = draft.pincode!;
    } else if (userLoc.postalCode != null && userLoc.postalCode!.isNotEmpty) {
      _pincodeCtrl.text = userLoc.postalCode!;
    }
    if (draft.contactPhone != null) _phoneCtrl.text = draft.contactPhone!;
    if (draft.addressType != null) _addressType = draft.addressType!;
  }

  @override
  void dispose() {
    _flatCtrl.dispose();
    _streetCtrl.dispose();
    _landmarkCtrl.dispose();
    _cityCtrl.dispose();
    _pincodeCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _detectLiveLocation() async {
    setState(() => _isLocating = true);
    final result =
        await (widget.locate ?? QuickFixLocationService.getCurrentAddress)();

    if (!mounted) return;
    setState(() {
      _isLocating = false;
      _location = result;
    });

    if (result.isSuccess) {
      setState(() {
        if (result.flatOrPremises != null &&
            result.flatOrPremises!.isNotEmpty &&
            _flatCtrl.text.isEmpty) {
          _flatCtrl.text = result.flatOrPremises!;
        }
        if (result.streetAndArea.isNotEmpty)
          _streetCtrl.text = result.streetAndArea;
        if (result.city != null && result.city!.isNotEmpty)
          _cityCtrl.text = result.city!;
        if (result.postalCode != null && result.postalCode!.isNotEmpty)
          _pincodeCtrl.text = result.postalCode!;
      });
    }
    if (_hasValidationErrors) _formKey.currentState?.validate();
  }

  Widget _locationStatus(QuickFixLocationResult result) {
    final color =
        result.isSuccess ? context.qfSuccessText : context.qfErrorText;
    final message = result.isSuccess
        ? 'Detected: ${result.shortDisplayLabel}${result.postalCode == null ? '' : ' (${result.postalCode})'}'
        : result.errorMessage ??
            'Unable to detect your location. Enter the address below.';
    return Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(
                result.isSuccess
                    ? Icons.check_circle_rounded
                    : Icons.error_outline,
                color: color,
                size: 18),
            const SizedBox(width: 6),
            Expanded(
                child: Text(message,
                    style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: color))),
          ]),
        ));
  }

  InputDecoration _inputDec(String label, String hint, IconData icon) {
    return InputDecoration(
      labelText: label,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      hintText: hint,
      prefixIcon: Icon(icon, color: context.qfBrandHighlight, size: 19),
    );
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      setState(() => _hasValidationErrors = false);
      ref.read(bookingFlowProvider.notifier).updateAddress(
            flatNo: _flatCtrl.text.trim(),
            streetAddress: _streetCtrl.text.trim(),
            landmark: _landmarkCtrl.text.trim(),
            city: _cityCtrl.text.trim(),
            pincode: _pincodeCtrl.text.trim(),
            contactPhone: _phoneCtrl.text.trim(),
            addressType: _addressType,
          );
      context.push('/pickup-slot');
    } else {
      setState(() => _hasValidationErrors = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackCityPincode =
        textScale >= 1.35 || MediaQuery.sizeOf(context).width < 360;
    final savedAddresses =
        ref.watch(savedAddressesProvider).valueOrNull ?? const [];

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: const QFAppBar(
        title: 'Doorstep Pickup Address',
        subtitle: 'Free doorstep pickup & return across all pin codes',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const QFStepIndicator(
              currentStep: 5,
              totalSteps: 7,
              title: 'Doorstep Address',
              subtitle: 'Technician Route',
            ),
            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 760,
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      if (_hasValidationErrors)
                        Semantics(
                          liveRegion: true,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color:
                                  context.qfErrorText.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: context.qfErrorText),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline_rounded,
                                    color: context.qfErrorText, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Please fix the highlighted required address fields below.',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: context.qfErrorText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // GPS Location Button
                      QFPressable(
                        onTap: _isLocating ? null : _detectLiveLocation,
                        semanticLabel: _isLocating
                            ? 'Acquiring GPS location'
                            : 'Use current GPS location for technician dispatch',
                        excludeChildSemantics: true,
                        pressedScale: 0.97,
                        focusBorderRadius: 18,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: context.qfSurface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                                color: context.qfAccessibleBorder
                                    .withValues(alpha: 0.6)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: _isLocating
                                    ? const Center(
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.accent,
                                          ),
                                        ),
                                      )
                                    : const Icon(Icons.my_location_rounded,
                                        color: AppColors.accent, size: 22),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isLocating
                                          ? 'Finding your location…'
                                          : 'Use Current GPS Location',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: context.qfTextPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _isLocating
                                          ? 'Looking up your area and PIN code'
                                          : 'We share rounded coordinates with a geocoding provider to find your area.',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        color: context.qfTextSecondary,
                                      ),
                                    ),
                                    if (!_isLocating && _location != null)
                                      _locationStatus(_location!),
                                  ],
                                ),
                              ),
                              if (!_isLocating)
                                Icon(Icons.chevron_right_rounded,
                                    color: context.qfTextPrimary),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      if (savedAddresses.isNotEmpty) ...[
                        Text(
                          'Saved Pickup Addresses',
                          style: TextStyle(
                            fontFamily: 'SpaceGrotesk',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: context.qfTextPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 52,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: savedAddresses.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final addr = savedAddresses[idx];
                              final label =
                                  (addr['label'] ?? 'Home').toString();
                              final line1 =
                                  (addr['addressLine1'] ?? '').toString();
                              final line2 =
                                  (addr['addressLine2'] ?? '').toString();
                              final city = (addr['city'] ?? '').toString();
                              final pin = (addr['postalCode'] ?? '').toString();
                              return QFPressable(
                                onTap: () {
                                  setState(() {
                                    _streetCtrl.text = line1;
                                    if (line2.isNotEmpty)
                                      _landmarkCtrl.text = line2;
                                    if (city.isNotEmpty) _cityCtrl.text = city;
                                    if (pin.isNotEmpty) _pincodeCtrl.text = pin;
                                    if (_addressTypes.contains(label)) {
                                      _addressType = label;
                                    } else {
                                      _addressType = 'Other';
                                    }
                                  });
                                },
                                semanticLabel:
                                    'Use saved $label address at $line1, $city',
                                excludeChildSemantics: true,
                                focusBorderRadius: 12,
                                child: Container(
                                  constraints: const BoxConstraints(
                                      minHeight: 48, maxWidth: 240),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: context.qfCard,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: context.qfBorder),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.bookmark_rounded,
                                          size: 16,
                                          color: context.qfAccentText),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          '$label • ${line1.isNotEmpty ? line1 : city}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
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
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Address Form Card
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
                              child: Text(
                                'Address Label',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: context.qfTextPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              children: _addressTypes.map((type) {
                                final isActive = _addressType == type;
                                return QFPressable(
                                  onTap: () =>
                                      setState(() => _addressType = type),
                                  selected: isActive,
                                  semanticLabel: 'Address label: $type',
                                  excludeChildSemantics: true,
                                  pressedScale: 0.95,
                                  focusBorderRadius: 24,
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 44),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 18, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: isActive
                                          ? AppColors.primary
                                          : context.qfSubtle,
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: isActive
                                            ? AppColors.accent
                                            : context.qfAccessibleBorder,
                                      ),
                                    ),
                                    child: Text(
                                      type,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: isActive
                                            ? Colors.white
                                            : context.qfTextPrimary,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 18),
                            TextFormField(
                              controller: _flatCtrl,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [
                                AutofillHints.streetAddressLine2
                              ],
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: context.qfTextPrimary,
                              ),
                              decoration: _inputDec(
                                'Flat / Building / House No. *',
                                'e.g. Flat 304, Emerald Heights',
                                Icons.home_work_outlined,
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Enter flat or house number'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _streetCtrl,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [
                                AutofillHints.streetAddressLine1
                              ],
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: context.qfTextPrimary,
                              ),
                              decoration: _inputDec(
                                'Street & Area *',
                                'e.g. 12th Main, 4th Cross, Indiranagar',
                                Icons.location_on_outlined,
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Enter street & locality'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _landmarkCtrl,
                              textInputAction: TextInputAction.next,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: context.qfTextPrimary,
                              ),
                              decoration: _inputDec(
                                'Nearby Landmark (Optional)',
                                'e.g. Opposite Metro Pillar 42',
                                Icons.place_outlined,
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (stackCityPincode) ...[
                              TextFormField(
                                controller: _cityCtrl,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [
                                  AutofillHints.addressCity
                                ],
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: context.qfTextPrimary,
                                ),
                                decoration: _inputDec('City *', 'Bengaluru',
                                    Icons.location_city_outlined),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Required'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _pincodeCtrl,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.postalCode],
                                maxLength: 6,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: context.qfTextPrimary,
                                ),
                                decoration: _inputDec('Pincode *', '560038',
                                        Icons.pin_drop_outlined)
                                    .copyWith(counterText: ''),
                                validator: (v) =>
                                    (v == null || v.trim().length != 6)
                                        ? '6 digits required'
                                        : null,
                              ),
                            ] else
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _cityCtrl,
                                      textInputAction: TextInputAction.next,
                                      autofillHints: const [
                                        AutofillHints.addressCity
                                      ],
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: context.qfTextPrimary,
                                      ),
                                      decoration: _inputDec(
                                          'City *',
                                          'Bengaluru',
                                          Icons.location_city_outlined),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                              ? 'Required'
                                              : null,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _pincodeCtrl,
                                      keyboardType: TextInputType.number,
                                      textInputAction: TextInputAction.next,
                                      autofillHints: const [
                                        AutofillHints.postalCode
                                      ],
                                      maxLength: 6,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: context.qfTextPrimary,
                                      ),
                                      decoration: _inputDec('Pincode *',
                                              '560038', Icons.pin_drop_outlined)
                                          .copyWith(counterText: ''),
                                      validator: (v) =>
                                          (v == null || v.trim().length != 6)
                                              ? '6 digits required'
                                              : null,
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [
                                AutofillHints.telephoneNumberNational
                              ],
                              onFieldSubmitted: (_) => _submit(),
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: context.qfTextPrimary,
                              ),
                              decoration: _inputDec(
                                'Pickup Contact Number *',
                                '9876543210',
                                Icons.phone_android_rounded,
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().length < 10)
                                      ? 'Enter 10-digit number'
                                      : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
            QFFlowBottomBar(
              maxWidth: 760,
              child: QFButton(
                label: 'Continue to Slot Selection',
                variant: QFButtonVariant.accent,
                suffixIcon: Icons.arrow_forward_rounded,
                onPressed: _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
