import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_config.dart';
import '../services/services.dart';
import '../theme/app_theme.dart';
import 'surfaces.dart';

/// Honest send sheet: shows the exact order/feedback text.
/// - When the company WhatsApp number is set: primary "Send on WhatsApp"
///   (opens wa.me with the text ready — the customer taps Send there),
///   plus Copy and Share.
/// - While the number is a placeholder: WhatsApp is not attempted at all;
///   Copy/Share are the primary actions and the reason is explained.
Future<void> showMessageSheet(
  BuildContext context, {
  required String title,
  required String message,
  String whatsappLabel = 'Send on WhatsApp',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final configured = AppConfig.whatsappConfigured;
      final media = MediaQuery.of(sheetContext);
      return Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.xl, AppSpace.md, AppSpace.xl, AppSpace.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.hairlineStrong,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xl),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: configured
                            ? AppColors.whatsapp.withValues(alpha: 0.12)
                            : AppColors.iceDeep,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(
                        configured
                            ? Icons.chat_rounded
                            : Icons.content_copy_rounded,
                        color: configured ? AppColors.whatsapp : AppColors.blueDark,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: AppText.title),
                          const SizedBox(height: 4),
                          Text(
                            configured
                                ? 'WhatsApp opens with this message ready. Tap Send there so it reaches us.'
                                : 'Copy or share this message with the company. Nothing is sent automatically.',
                            style: AppText.bodyMuted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!configured) ...[
                  const SizedBox(height: AppSpace.lg),
                  const NoteBanner(
                    icon: Icons.info_outline_rounded,
                    title: 'WhatsApp number not set yet',
                    body:
                        'The company’s WhatsApp number is not set up in this build yet, so the WhatsApp button is switched off. Copy or share the message instead.',
                    tone: NoteTone.warning,
                  ),
                ],
                const SizedBox(height: AppSpace.lg),
                ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: media.size.height * 0.34),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpace.lg),
                    decoration: BoxDecoration(
                      color: AppColors.ice,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.hairline),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        message,
                        style: AppText.body.copyWith(fontSize: 13.5, height: 1.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xl),
                if (configured) ...[
                  FilledButton.icon(
                    onPressed: () async {
                      final ok = await WhatsAppService.openWhatsApp(message);
                      if (!sheetContext.mounted) return;
                      if (ok) {
                        Navigator.of(sheetContext).pop();
                      } else {
                        showAppSnack(
                          sheetContext,
                          "WhatsApp didn't open. Use Copy or Share instead.",
                        );
                      }
                    },
                    icon: const Icon(Icons.chat_rounded, size: 20),
                    label: Text(whatsappLabel),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.whatsapp,
                      foregroundColor: AppColors.onDark,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                ],
                Row(
                  children: [
                    Expanded(
                      child: configured
                          ? OutlinedButton.icon(
                              onPressed: () => _copy(sheetContext, message),
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text('Copy'),
                            )
                          : FilledButton.icon(
                              onPressed: () => _copy(sheetContext, message),
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text('Copy'),
                            ),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Share.share(message),
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                        label: const Text('Share'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Future<void> _copy(BuildContext context, String message) async {
  await Clipboard.setData(ClipboardData(text: message));
  if (context.mounted) showAppSnack(context, 'Message copied');
}
