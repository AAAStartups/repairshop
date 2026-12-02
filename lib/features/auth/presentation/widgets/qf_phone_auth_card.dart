import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/qf_button.dart';
import '../controllers/auth_controller.dart';

/// Shared, WCAG-compliant Phone + OTP authentication form used by
/// LoginScreen, Guest Profile, and Checkout Verification Sheet.
class QFPhoneAuthCard extends ConsumerStatefulWidget {
  final String title;
  final String subtitle;
  final String verifyButtonLabel;
  final VoidCallback? onSuccess;
  final VoidCallback? onClose;

  const QFPhoneAuthCard({
    super.key,
    this.title = 'Sign in with Mobile',
    this.subtitle = 'Quick verification with one-time SMS passcode',
    this.verifyButtonLabel = 'Verify & Continue',
    this.onSuccess,
    this.onClose,
  });

  @override
  ConsumerState<QFPhoneAuthCard> createState() => _QFPhoneAuthCardState();
}

class _QFPhoneAuthCardState extends ConsumerState<QFPhoneAuthCard> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _otpSent = false;
  int _resendSeconds = 30;
  String? _localError;
  Timer? _timer;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startResendTimer() {
    _timer?.cancel();
    setState(() => _resendSeconds = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds > 0) {
        setState(() => _resendSeconds--);
      } else {
        t.cancel();
      }
    });
  }

  Future<void> _handleSendOtp() async {
    final rawDigits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (rawDigits.length < 10) {
      setState(() => _localError = 'Please enter a valid 10-digit mobile number.');
      return;
    }
    setState(() => _localError = null);
    await ref.read(authProvider.notifier).sendOtp(rawDigits);
    if (!mounted) return;
    final auth = ref.read(authProvider);
    if (auth.error == null) {
      setState(() => _otpSent = true);
      _startResendTimer();
    }
  }

  Future<void> _handleVerifyOtp() async {
    final code = _otpCtrl.text.trim();
    if (code.length < 4) {
      setState(() => _localError = 'Please enter the verification code.');
      return;
    }
    setState(() => _localError = null);
    final success = await ref.read(authProvider.notifier).verifyOtp(code);
    if (!mounted) return;
    if (success) {
      widget.onSuccess?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final errorMessage = _localError ?? auth.error;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.qfBrandHighlight.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.lock_rounded, color: context.qfBrandHighlight, size: 22),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Semantics(
                header: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: context.qfTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: context.qfTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.onClose != null)
              IconButton(
                tooltip: 'Close',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: widget.onClose,
                icon: Icon(Icons.close_rounded, color: context.qfTextSecondary),
              ),
          ],
        ),
        const SizedBox(height: 20),

        if (!_otpSent) ...[
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            onSubmitted: (_) => auth.isLoading ? null : _handleSendOtp(),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.qfTextPrimary,
            ),
            decoration: InputDecoration(
              labelText: 'Mobile Number',
              floatingLabelBehavior: FloatingLabelBehavior.always,
              hintText: '98765 43210',
              prefixIcon: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Text(
                  '+91',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: context.qfTextPrimary,
                  ),
                ),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
            ),
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                errorMessage,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.qfErrorText,
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          QFButton(
            label: 'Get Verification Code',
            isLoading: auth.isLoading,
            onPressed: auth.isLoading ? null : _handleSendOtp,
          ),
        ] else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Code sent to +91 ${_phoneCtrl.text.trim()}',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.qfTextSecondary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  _timer?.cancel();
                  setState(() {
                    _otpSent = false;
                    _localError = null;
                  });
                },
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: context.qfBrandHighlight,
                ),
                child: const Text(
                  'Edit number',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '6-Digit Verification Code',
            style: TextStyle(
              fontFamily: 'SpaceMono',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: context.qfTextSecondary,
            ),
          ),
          const SizedBox(height: 8),
          _SegmentedOtpPinField(
            controller: _otpCtrl,
            enabled: !auth.isLoading,
            onCompleted: (_) => _handleVerifyOtp(),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _resendSeconds == 0 && !auth.isLoading ? _handleSendOtp : null,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: context.qfBrandHighlight,
              ),
              child: Text(
                _resendSeconds > 0 ? 'Resend in ${_resendSeconds}s' : 'Resend Code',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: 4),
            Semantics(
              liveRegion: true,
              child: Text(
                errorMessage,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.qfErrorText,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          QFButton(
            label: widget.verifyButtonLabel,
            variant: QFButtonVariant.accent,
            isLoading: auth.isLoading,
            onPressed: auth.isLoading ? null : _handleVerifyOtp,
          ),
        ],
      ],
    );
  }
}

class _SegmentedOtpPinField extends StatefulWidget {
  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String> onCompleted;

  const _SegmentedOtpPinField({
    required this.controller,
    required this.enabled,
    required this.onCompleted,
  });

  @override
  State<_SegmentedOtpPinField> createState() => _SegmentedOtpPinFieldState();
}

class _SegmentedOtpPinFieldState extends State<_SegmentedOtpPinField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onUpdate);
    _focusNode.addListener(_onUpdate);
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onUpdate);
    _focusNode.removeListener(_onUpdate);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text;
    final hasFocus = _focusNode.hasFocus;
    final activeIdx = code.length.clamp(0, 5);

    return GestureDetector(
      onTap: () {
        if (widget.enabled) _focusNode.requestFocus();
      },
      child: SizedBox(
        height: 58,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ExcludeSemantics(
              child: Row(
                children: List.generate(6, (i) {
                  final hasChar = i < code.length;
                  final isCurrent = hasFocus && i == activeIdx;
                  final ch = hasChar ? code[i] : '';
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      height: 56,
                      margin: EdgeInsets.only(right: i < 5 ? 8 : 0),
                      decoration: BoxDecoration(
                        color: hasChar ? context.qfCard : context.qfSubtle,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isCurrent
                              ? AppColors.accent
                              : (hasChar ? context.qfTextPrimary : context.qfBorder),
                          width: isCurrent ? 2 : 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          hasChar ? ch : (isCurrent ? '—' : '·'),
                          style: TextStyle(
                            fontFamily: 'SpaceMono',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: hasChar
                                ? context.qfTextPrimary
                                : (isCurrent ? context.qfAccentText : context.qfTextSecondary),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Opacity(
              opacity: 0.01,
              child: TextField(
                focusNode: _focusNode,
                controller: widget.controller,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (v) {
                  if (v.length == 6 && widget.enabled) {
                    widget.onCompleted(v);
                  }
                },
                onSubmitted: (v) {
                  if (v.length == 6 && widget.enabled) {
                    widget.onCompleted(v);
                  }
                },
                decoration: const InputDecoration(
                  labelText: '6-Digit Verification Code',
                  counterText: '',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
