import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/widgets/glow_widgets.dart';
import 'package:anbucheck/app/core/widgets/self_care_widgets.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_contact_form.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_forms.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_form_views.dart';

IconData selfCareMethodIcon(SelfCareMethod method) => switch (method) {
      SelfCareMethod.email => Icons.mail_outline_rounded,
      SelfCareMethod.sms => Icons.sms_outlined,
      SelfCareMethod.phone => Icons.call_outlined,
    };

String selfCareMethodName(SelfCareMethod method) => 'self_care_method_${method.name}'.tr;

/// 연락받을 분 한 곳을 추가하거나 바꾸는 창.
///
/// 방법이 하나뿐이면(지금은 이메일) 고르는 버튼 없이 입력칸만 보여 준다.
class SelfCareContactDialog extends StatefulWidget {
  const SelfCareContactDialog({
    super.key,
    required this.options,
    required this.myEmail,
    required this.others,
    this.initial,
    this.checkEmail,
  });

  final SelfCareOptions options;
  final String myEmail;

  /// 이미 추가한 곳(지금 고치는 줄은 빼고)
  final List<SelfCareContact> others;
  final SelfCareContact? initial;

  /// 메일을 받을 수 있는 주소인지 묻는다. 없으면 모양만 본다.
  final Future<bool> Function(String email)? checkEmail;

  static Future<SelfCareContact?> show({
    required SelfCareOptions options,
    required String myEmail,
    required List<SelfCareContact> others,
    SelfCareContact? initial,
    Future<bool> Function(String email)? checkEmail,
  }) =>
      AppDialog.show<SelfCareContact>(
        SelfCareContactDialog(
          options: options,
          myEmail: myEmail,
          others: others,
          initial: initial,
          checkEmail: checkEmail,
        ),
        barrierDismissible: false, // 바깥을 잘못 눌러 쓰던 주소가 사라지지 않게
      );

  @override
  State<SelfCareContactDialog> createState() => _SelfCareContactDialogState();
}

class _SelfCareContactDialogState extends State<SelfCareContactDialog> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  late SelfCareMethod _method = widget.initial?.method ?? _methods.first;
  late SelfCareCountry? _country = _initialCountry();

  /// 서버가 꺼 둔 방법이라도 이미 저장된 줄을 고칠 때는 보여 준다.
  late final List<SelfCareMethod> _methods = [
    for (final m in SelfCareMethod.values)
      if (widget.options.methods.contains(m) || widget.initial?.method == m) m,
  ];

  bool _checking = false;

  /// 서버가 메일을 받을 수 없다고 한 주소 — 고치면 안내가 사라진다
  String? _unreachable;

  bool get _isEmail => _method == SelfCareMethod.email;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) _input.text = _textOf(initial);
    // 창이 다 나타난 뒤 키보드를 올린다. 고르는 방법이 여러 개면 먼저 방법을 보게 둔다.
    if (_methods.length == 1) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// 저장된 나라 → 이 휴대폰의 나라 → 목록의 첫 나라
  SelfCareCountry? _initialCountry() {
    final list = widget.options.countries;
    final initial = widget.initial;
    SelfCareCountry? byId(String? id) => list.firstWhereOrNull((c) => c.id == id?.toUpperCase());
    if (initial != null && initial.method != SelfCareMethod.email) {
      final found =
          byId(initial.country) ?? list.firstWhereOrNull((c) => initial.value.startsWith('${c.code} '));
      if (found != null) return found;
    }
    return byId(Get.deviceLocale?.countryCode) ?? list.firstOrNull;
  }

  String _textOf(SelfCareContact contact) {
    final country = _country;
    if (contact.method == SelfCareMethod.email || country == null) return contact.value;
    return SelfCarePhoneRule.toInput(country, contact.value);
  }

  SelfCareContact? get _contact {
    final text = _input.text.trim();
    if (_isEmail) {
      return SelfCareEmailRule.isValid(text) ? SelfCareContact(method: _method, value: text) : null;
    }
    final country = _country;
    if (country == null ||
        !SelfCarePhoneRule.isValid(country, text, mobileOnly: _method == SelfCareMethod.sms)) {
      return null;
    }
    return SelfCareContact(
      method: _method,
      value: SelfCarePhoneRule.toValue(country, text),
      country: country.id,
    );
  }

  String? get _errorKey {
    final contact = _contact;
    if (contact == null) {
      final country = _country;
      return !_isEmail && country != null && SelfCarePhoneRule.looksComplete(country, _input.text)
          ? 'self_care_contact_phone_wrong'
          : null;
    }
    if (_isEmail && contact.value == _unreachable) return 'self_care_contact_email_wrong';
    if (SelfCareContactsForm.isMine(contact, widget.myEmail)) return 'self_care_contact_same';
    if (widget.others.any((c) => c.key == contact.key)) {
      return _isEmail ? 'self_care_contact_duplicate_email' : 'self_care_contact_duplicate_phone';
    }
    return null;
  }

  void _pickMethod(SelfCareMethod method) {
    if (method == _method) return;
    setState(() {
      _method = method;
      // 처음 저장된 방법으로 돌아오면 그 값을 되살린다
      _input.text = widget.initial?.method == method ? _textOf(widget.initial!) : '';
    });
  }

  Future<void> _pickCountry() async {
    _focus.unfocus();
    final picked = await AppDialog.show<SelfCareCountry>(
      _CountryDialog(countries: widget.options.countries, selected: _country),
    );
    if (picked != null && mounted) setState(() => _country = picked);
  }

  Future<void> _submit() async {
    final contact = _contact;
    if (contact == null || _errorKey != null || _checking) return;
    final check = widget.checkEmail;
    if (_isEmail && check != null && contact.key != widget.initial?.key) {
      setState(() => _checking = true);
      final ok = await check(contact.value);
      if (!mounted) return;
      setState(() => _checking = false);
      // 묻는 사이에 고쳤으면 옛 주소를 넣지 않고 다시 누르게 한다
      if (_contact?.key != contact.key) return;
      if (!ok) {
        setState(() => _unreachable = contact.value);
        return;
      }
    }
    Get.back<SelfCareContact>(result: contact);
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.initial == null;
    final error = _errorKey;
    return GlassDialogCard(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isNew ? 'self_care_contact_add_title'.tr : 'self_care_contact_edit_title'.tr,
              textAlign: TextAlign.center,
              style: AppTextTheme.headlineMedium(color: GlassColors.title, fw: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            if (_methods.length > 1) ...[
              for (final method in _methods) ...[
                _MethodRow(
                  method: method,
                  selected: method == _method,
                  onTap: () => _pickMethod(method),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
            ],
            Text(
              switch (_method) {
                SelfCareMethod.email => 'self_care_method_email'.tr,
                SelfCareMethod.sms => 'self_care_field_mobile'.tr,
                SelfCareMethod.phone => 'self_care_field_phone'.tr,
              },
              style: AppTextTheme.labelMedium(color: GlassColors.title, fw: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            if (_isEmail)
              SelfCareField(
                key: const ValueKey('email'),
                controller: _input,
                focusNode: _focus,
                hint: 'younghee@example.com',
                semanticLabel: 'self_care_method_email'.tr,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
                onChanged: (_) => setState(() {}),
              )
            else
              // 번호는 어느 언어에서나 왼쪽에서 오른쪽으로 쓴다(아랍어 포함)
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      button: true,
                      label: 'self_care_country_title'.tr,
                      child: SelfCareOutlineButton(
                        label: '${_country?.code ?? ''} ▾',
                        line: PaperStyle.neutralLine,
                        height: 52.h,
                        onPressed: _pickCountry,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: SelfCareField(
                        key: const ValueKey('phone'),
                        controller: _input,
                        focusNode: _focus,
                        hint: _country?.example,
                        semanticLabel: _method == SelfCareMethod.sms
                            ? 'self_care_field_mobile'.tr
                            : 'self_care_field_phone'.tr,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9+() .-]')),
                          LengthLimitingTextInputFormatter(24),
                        ],
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
            if (error != null) SelfCareErrorText(error.tr),
            const SizedBox(height: 20),
            GlowPillButton(
              label: isNew ? 'self_care_add'.tr : 'common_save'.tr,
              height: 56,
              onPressed: _contact == null || error != null || _checking ? null : _submit,
            ),
            TextButton(
              onPressed: () => Get.back<SelfCareContact>(),
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(
                'common_cancel'.tr,
                style: TextStyle(color: GlassColors.body, fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 방법 한 줄 — 언어마다 글자 길이가 달라 가로로 나열하지 않는다.
class _MethodRow extends StatelessWidget {
  const _MethodRow({required this.method, required this.selected, required this.onTap});

  final SelfCareMethod method;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = GuardianPalette.accent;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: BoxConstraints(minHeight: 48.h),
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
          decoration: PaperStyle.box(line: selected ? accent : PaperStyle.neutralLine, width: 1, radius: 14.r),
          child: Row(
            children: [
              Icon(selfCareMethodIcon(method), size: 20.w, color: accent),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  selfCareMethodName(method),
                  style: AppTextTheme.bodyMedium(color: GlassColors.title, fw: FontWeight.w700),
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                size: 22.w,
                color: selected ? accent : AppColors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 나라 선택 — 목록과 나라 이름은 서버가 준다.
class _CountryDialog extends StatelessWidget {
  const _CountryDialog({required this.countries, required this.selected});

  final List<SelfCareCountry> countries;
  final SelfCareCountry? selected;

  @override
  Widget build(BuildContext context) {
    final accent = GuardianPalette.accent;
    return GlassDialogCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 24, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'self_care_country_title'.tr,
              textAlign: TextAlign.center,
              style: AppTextTheme.headlineMedium(color: GlassColors.title, fw: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            // 나라가 많아도 카메라·상태 표시줄까지 올라가지 않게 높이를 정해 둔다
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: countries.length,
                itemBuilder: (context, index) {
                  final country = countries[index];
                  final on = country.id == selected?.id;
                  return Semantics(
                    selected: on,
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12.r),
                      onTap: () => Get.back<SelfCareCountry>(result: country),
                      child: Container(
                        constraints: BoxConstraints(minHeight: 48.h),
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                country.name,
                                style: AppTextTheme.bodyMedium(
                                  color: GlassColors.title,
                                  fw: on ? FontWeight.w800 : FontWeight.w500,
                                ),
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Text(
                              country.code,
                              textDirection: TextDirection.ltr,
                              style: AppTextTheme.bodyMedium(color: GlassColors.body, fw: FontWeight.w700),
                            ),
                            SizedBox(
                              width: 28.w,
                              child: on ? Icon(Icons.check_rounded, size: 20.w, color: accent) : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            TextButton(
              onPressed: () => Get.back<SelfCareCountry>(),
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(
                'common_cancel'.tr,
                style: TextStyle(color: GlassColors.body, fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
