/// ONE place for every company value Kabir/the company will replace.
///
/// Search for "PLACEHOLDER" — those values MUST be replaced with real
/// details before customers use the app. The app demos gracefully with
/// placeholders: it warns instead of opening broken WhatsApp/UPI links,
/// and always shows the order text with Copy/Share fallback.
class AppConfig {
  AppConfig._();

  static const String companyName = 'Mahidhara Farms';
  static const String appVersion = '2.7.0';
  static const String tagline =
      'Seed to plate — cold-pressed oils & natural products';
  static const String legalName =
      'Mahidhara Farmers Producer Company Limited (MFPCL)';
  static const String email = 'mahidharafoods@gmail.com';
  static const String website = 'mahidharafarms.com';

  /// Company WhatsApp number with country code, digits only
  /// (example format: '919876543210'). Supplied at BUILD time from the
  /// environment — never stored in Supabase, never committed to source:
  ///   flutter build apk --release --dart-define=WHATSAPP_NUMBER=91XXXXXXXXXX
  /// or put WHATSAPP_NUMBER=... in a local .env file (gitignored) and
  /// build with --dart-define-from-file=.env
  /// Without it, the placeholder keeps WhatsApp links safely disabled
  /// (Copy/Share fallback). Note: any value compiled into an APK can be
  /// extracted from the APK — env keeps it out of the database/source,
  /// it does not make a shipped number secret from customers.
  static const String whatsappNumber = String.fromEnvironment(
    'WHATSAPP_NUMBER',
    defaultValue: '91XXXXXXXXXX',
  );

  /// PLACEHOLDER: company UPI ID that receives payments.
  static const String upiId = 'yourupi@bank';

  /// Name shown in the customer's UPI app.
  static const String upiPayeeName = companyName;

  /// Optional: asset path of a printed/static QR image to also show.
  /// Leave null — the app generates a dynamic QR with the exact amount.
  static const String? staticQrAsset = null;

  /// Delivery pricing (rupees).
  static const int deliveryFee = 0; // Delivery is FREE
  static const int freeDeliveryAbove = 999;

  /// 0 = no minimum order (matches Supabase seed; change anytime).
  static const int minimumOrder = 0;

  /// PLACEHOLDER: where the company delivers. (Non-const so a demo/
  /// capture build can seed presentable values; defaults unchanged.)
  static String deliveryAreas =
      'Home delivery — please confirm your area with us';
  static String supportTimings = 'Mon–Sat, 9 AM – 6 PM';
  static String companyAddress =
      '#1-4-941/98, Bakaram, Hyderabad, Telangana 500020';

  /// PLACEHOLDER: legal details to add when available.
  static String fssaiLicence = 'FSSAI details available on request';

  // ---- Supabase (FREE TIER, separate Mahidhara Farms project) ----
  // PLACEHOLDERS: paste Project URL + publishable/anon key here after
  // creating the project (see docs/SUPABASE_SETUP.md). These two values
  // are safe in the app because Row Level Security protects the data.
  // NEVER put the service_role/secret key or database password here.
  // While empty, the app runs fully local (bundled catalogue +
  // on-phone history + WhatsApp orders).
  static const String supabaseUrl = 'https://lbpptfynmotbgyyncavz.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_A05XFN1Q0Y492aXubQD9Fg_948KAgew';

  static bool get supabaseConfigured =>
      supabaseUrl.startsWith('https://') &&
      supabaseUrl.contains('.supabase.co') &&
      supabaseAnonKey.length > 20 &&
      !supabaseAnonKey.contains('PLACEHOLDER');

  // Runtime values fetched from Supabase app_settings (when configured).
  // They override the placeholders above only when they look real.
  static String? remoteWhatsappNumber;
  static String? remoteOperationsWhatsappNumber;
  static String? remoteUpiId;
  // Customer-support persons, managed in Supabase app_settings
  // (support_1_name/number, support_2_name/number). Never hard-code
  // a support number in the app.
  static String? remoteSupport1Name;
  static String? remoteSupport1Number;
  static String? remoteSupport2Name;
  static String? remoteSupport2Number;
  static String? remoteSupportTimings;

  // WhatsApp number is managed in Supabase app_settings (owner decision
  // 2026-12-30): a valid remote value wins; env/placeholder is fallback.
  static String get effectiveWhatsappNumber => (remoteWhatsappNumber != null &&
          RegExp(r'^\d{11,15}$').hasMatch(remoteWhatsappNumber!))
      ? remoteWhatsappNumber!
      : whatsappNumber;

  /// Operations number receives orders + payment screenshots.
  static String get effectiveOperationsNumber =>
      (remoteOperationsWhatsappNumber != null &&
              RegExp(r'^\d{11,15}$').hasMatch(remoteOperationsWhatsappNumber!))
          ? remoteOperationsWhatsappNumber!
          : effectiveWhatsappNumber;

  static String get effectiveUpiId => (remoteUpiId != null &&
          RegExp(r'^[\w.\-]{2,}@[a-zA-Z]{2,}').hasMatch(remoteUpiId!) &&
          remoteUpiId != 'yourupi@bank')
      ? remoteUpiId!
      : upiId;

  static bool get whatsappConfigured =>
      RegExp(r'^\d{11,15}$').hasMatch(effectiveWhatsappNumber);

  static bool get upiConfigured =>
      RegExp(r'^[\w.\-]{2,}@[a-zA-Z]{2,}').hasMatch(effectiveUpiId) &&
      effectiveUpiId != 'yourupi@bank';

  static bool _validNumber(String? n) =>
      n != null && RegExp(r'^\d{11,15}$').hasMatch(n);

  /// The two support persons shown in the app. Numbers come from the
  /// database: support_1/support_2 settings first, then the company
  /// WhatsApp and operations numbers already in app_settings.
  static List<SupportContact> get supportContacts {
    final out = <SupportContact>[];
    void add(String label, String? number) {
      if (!_validNumber(number)) return;
      if (out.any((c) => c.number == number)) return;
      out.add(SupportContact(
          label.trim().isEmpty ? 'Customer Support' : label.trim(), number!));
    }

    add(
        remoteSupport1Name ?? 'Customer Support',
        _validNumber(remoteSupport1Number)
            ? remoteSupport1Number
            : effectiveWhatsappNumber);
    add(
        remoteSupport2Name ?? 'Operations Support',
        _validNumber(remoteSupport2Number)
            ? remoteSupport2Number
            : effectiveOperationsNumber);
    return out;
  }

  static String get effectiveSupportTimings =>
      (remoteSupportTimings != null && remoteSupportTimings!.trim().isNotEmpty)
          ? remoteSupportTimings!.trim()
          : supportTimings;
}

/// One tappable customer-support person (name + phone from database).
class SupportContact {
  final String label;
  final String number; // digits with country code
  const SupportContact(this.label, this.number);

  /// "+91 98765 43210" style display for Indian numbers.
  String get display {
    if (number.length == 12 && number.startsWith('91')) {
      return '+91 ${number.substring(2, 7)} ${number.substring(7)}';
    }
    return '+$number';
  }
}
