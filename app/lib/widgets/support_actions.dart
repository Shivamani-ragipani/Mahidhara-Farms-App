import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../services/services.dart';
import '../theme/app_theme.dart';
import 'surfaces.dart';

/// Customer-support actions. Numbers come from the database
/// (AppConfig.supportContacts) — never hard-coded here.
/// Tapping WhatsApp opens a chat with NO pre-filled message;
/// placing an order never opens WhatsApp by itself.

Future<void> _openWhatsApp(BuildContext context, SupportContact c) async {
  HapticFeedback.selectionClick();
  final ok = await WhatsAppService.openWhatsAppChat(c.number);
  if (!ok && context.mounted) {
    showAppSnack(context, 'WhatsApp could not open. Please call ${c.display}');
  }
}

Future<void> _call(BuildContext context, SupportContact c) async {
  HapticFeedback.selectionClick();
  final ok = await WhatsAppService.callNumber(c.number);
  if (!ok && context.mounted) {
    showAppSnack(context, 'Could not start the call. Please dial ${c.display}');
  }
}

/// Big WhatsApp + Call buttons for one support person.
class SupportButtons extends StatelessWidget {
  final SupportContact contact;
  const SupportButtons({super.key, required this.contact});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () => _openWhatsApp(context, contact),
            icon: const Icon(Icons.chat_rounded, size: 20),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('WhatsApp', maxLines: 1, softWrap: false),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.whatsapp,
              foregroundColor: AppColors.onDark,
              minimumSize: const Size.fromHeight(54),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _call(context, contact),
            icon: const Icon(Icons.call_rounded, size: 20),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Call us', maxLines: 1, softWrap: false),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
          ),
        ),
      ],
    );
  }
}

/// One support person card: name, tappable number, WhatsApp + Call.
class SupportContactCard extends StatelessWidget {
  final SupportContact contact;
  const SupportContactCard({super.key, required this.contact});

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.iceDeep,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  color: AppColors.blueDark,
                  size: 26,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(contact.label, style: AppText.label),
                    const SizedBox(height: 2),
                    InkWell(
                      onTap: () => _call(context, contact),
                      child: Text(
                        contact.display,
                        style: AppText.bodyStrong.copyWith(
                          fontSize: 18,
                          color: AppColors.blueDark,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          SupportButtons(contact: contact),
        ],
      ),
    );
  }
}

/// Compact "Need help?" block for checkout / success / order screens.
/// Uses the first support person; the Support tab shows both.
class SupportHelpBlock extends StatelessWidget {
  const SupportHelpBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final contacts = AppConfig.supportContacts;
    if (contacts.isEmpty) return const SizedBox.shrink();
    return SurfaceCard(
      color: AppColors.iceDeep,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.support_agent_rounded,
                color: AppColors.blueDark,
                size: 22,
              ),
              SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text('Need help? Talk to us', style: AppText.label),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${contacts.first.label} · ${contacts.first.display} · '
            '${AppConfig.effectiveSupportTimings}',
            style: AppText.caption,
          ),
          const SizedBox(height: AppSpace.md),
          SupportButtons(contact: contacts.first),
        ],
      ),
    );
  }
}
