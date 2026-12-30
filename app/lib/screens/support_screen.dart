import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../controllers/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

/// Customer Support tab (bottom-right). Shows the two support persons
/// from the database with big WhatsApp and Call buttons.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    // Rebuild when live settings arrive from Supabase.
    return Obx(() {
      controller.settings.value;
      final contacts = AppConfig.supportContacts;
      return SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.page, AppSpace.xl, AppSpace.page, AppSpace.xxl),
          children: [
            const Center(child: BrandMark(size: 84)),
            const SizedBox(height: AppSpace.md),
            const SectionHeader(
              eyebrow: 'Customer Support',
              title: 'We are here to help',
              subtitle: 'Call us or message us on WhatsApp. '
                  'Tap a number to call directly.',
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                const Icon(Icons.schedule_rounded,
                    size: 18, color: AppColors.blueDark),
                const SizedBox(width: AppSpace.sm),
                Text(AppConfig.effectiveSupportTimings,
                    style: AppText.bodyStrong),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            if (contacts.isEmpty)
              const SurfaceCard(
                child: Text(
                  'Support numbers are being updated. '
                  'Please try again in a little while.',
                  style: AppText.body,
                ),
              )
            else
              for (final c in contacts) ...[
                SupportContactCard(contact: c),
                const SizedBox(height: AppSpace.md),
              ],
            const SizedBox(height: AppSpace.sm),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Mahidhara Farms', style: AppText.label),
                  const SizedBox(height: 6),
                  Text(AppConfig.legalName, style: AppText.bodyMuted),
                  Text(AppConfig.companyAddress, style: AppText.bodyMuted),
                  const SizedBox(height: AppSpace.md),
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse('https://${AppConfig.website}'),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.language_rounded, size: 19),
                    label: Text(AppConfig.website),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50)),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
