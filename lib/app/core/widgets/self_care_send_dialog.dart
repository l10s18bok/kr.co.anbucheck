import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/widgets/glow_widgets.dart';
import 'package:anbucheck/app/core/widgets/self_care_widgets.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_forms.dart';

/// [저장된 메시지 보내기] — 저장된 글을 보여 주고 그 자리에서 고쳐 보낸다.
///
/// 보내기에 실패하면 고친 글이 사라지지 않게 창을 닫지 않고 이유만 적는다.
class SelfCareSendDialog extends StatefulWidget {
  const SelfCareSendDialog({super.key, required this.message, required this.onSend});

  final String message;

  /// 서버가 받았으면 true
  final Future<bool> Function(String text) onSend;

  /// 보낸 글을 돌려준다. 보내지 않고 닫으면 null.
  static Future<String?> show({required String message, required Future<bool> Function(String text) onSend}) =>
      AppDialog.show<String>(
        SelfCareSendDialog(message: message, onSend: onSend),
        barrierDismissible: false, // 바깥을 잘못 눌러 고치던 글이 사라지지 않게
      );

  @override
  State<SelfCareSendDialog> createState() => _SelfCareSendDialogState();
}

class _SelfCareSendDialogState extends State<SelfCareSendDialog> {
  late final _input = TextEditingController(text: widget.message);
  bool _sending = false;
  bool _failed = false;

  String get _text => _input.text.trim();
  bool get _hasLink => SelfCareMessageForm.containsLink(_text);

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final text = _text;
    setState(() {
      _sending = true;
      _failed = false;
    });
    final ok = await widget.onSend(text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(text);
      return;
    }
    setState(() {
      _sending = false;
      _failed = true;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_sending,
        child: GlassDialogCard(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: ToneBadge(tone: GlowTone.neutral, icon: Icons.mail_outline_rounded, size: 56)),
                Text(
                  'self_care_send_title'.tr,
                  textAlign: TextAlign.center,
                  style: AppTextTheme.headlineMedium(color: GlassColors.title, fw: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                SelfCareField(
                  controller: _input,
                  enabled: !_sending,
                  hint: 'self_care_message_hint'.tr,
                  semanticLabel: 'self_care_message'.tr,
                  maxLines: 7,
                  keyboardType: TextInputType.multiline,
                  inputFormatters: [LengthLimitingTextInputFormatter(SelfCareEntity.messageMax)],
                  onChanged: (_) => setState(() => _failed = false),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: SelfCareNote('${_input.text.characters.length} / ${SelfCareEntity.messageMax}'),
                ),
                if (_hasLink) _Problem('self_care_message_link'.tr),
                const SizedBox(height: 6),
                if (_failed)
                  _Problem('self_care_send_failed'.tr)
                else
                  Text(
                    'self_care_send_body'.tr,
                    style: AppTextTheme.bodyMedium(color: GlassColors.body).copyWith(height: 1.5),
                  ),
                const SizedBox(height: 20),
                GlowPillButton(
                  label: 'self_care_send_confirm'.tr,
                  onPressed: _sending || _text.isEmpty || _hasLink ? null : _send,
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _sending ? null : () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  child: Text(
                    'common_cancel'.tr,
                    style: TextStyle(color: GlassColors.body, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _Problem extends StatelessWidget {
  const _Problem(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Text(
          text,
          style: AppTextTheme.bodyMedium(color: SelfCareColors.orange, fw: FontWeight.w700).copyWith(height: 1.5),
        ),
      );
}
