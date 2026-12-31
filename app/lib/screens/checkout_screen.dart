import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_config.dart';
import '../controllers/app_controller.dart';
import '../models/models.dart';
import '../services/services.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class CheckoutScreen extends StatefulWidget {
  final PaymentMethod initialMethod;
  const CheckoutScreen({super.key, this.initialMethod = PaymentMethod.cod});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shake = GlobalKey<ShakeWidgetState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _pincode;
  late final TextEditingController _landmark;
  final _note = TextEditingController();
  late PaymentMethod _method = widget.initialMethod;
  var _autovalidate = AutovalidateMode.disabled;
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    final p = Get.find<AppController>().profile.value;
    _name = TextEditingController(text: p.name);
    _phone = TextEditingController(text: p.phone);
    _address = TextEditingController(text: p.address);
    _pincode = TextEditingController(text: p.pincode);
    _landmark = TextEditingController(text: p.landmark);
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _pincode, _landmark, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  CustomerProfile _customer() => CustomerProfile(
    name: _name.text.trim(),
    phone: Validators.normalizePhone(_phone.text),
    address: _address.text.trim(),
    pincode: _pincode.text.trim(),
    landmark: _landmark.text.trim(),
  );

  Future<void> _continue() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
      _shake.currentState?.shake();
      HapticFeedback.mediumImpact();
      return;
    }
    final controller = Get.find<AppController>();
    if (controller.cart.isEmpty) {
      showAppSnack(context, 'Your cart is empty.');
      return;
    }
    FocusScope.of(context).unfocus();
    if (_method == PaymentMethod.upi) {
      HapticFeedback.selectionClick();
      final quote = await controller.quoteUpi();
      if (!mounted) return;
      if (quote == null) {
        showAppSnack(
          context,
          'Could not confirm prices right now. Check your connection and try again.',
        );
        return;
      }
      Navigator.of(context).push(
        appRoute(
          UpiPaymentScreen(
            orderId: quote['order_code'].toString(),
            quoteId: quote['quote_id'].toString(),
            quoteTotalRupees: ((quote['total_paise'] as num) / 100).round(),
            customer: _customer(),
            note: _note.text.trim(),
          ),
        ),
      );
      return;
    }
    setState(() => _placing = true);
    final Order order;
    try {
      order = await controller.placeOrder(
        customer: _customer(),
        paymentMethod: PaymentMethod.cod,
        note: _note.text.trim(),
      );
    } on OrderRejectedException catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      showAppSnack(context, e.message);
      return;
    } on OrderNotSubmittedException catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      showAppSnack(context, e.message);
      return;
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    Navigator.of(context).pushAndRemoveUntil(
      appRoute(OrderSuccessScreen(order: order)),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return PopScope(
      canPop: !_placing,
      child: Scaffold(
        backgroundColor: AppColors.ice,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('Checkout'),
        ),
        body: Form(
          key: _formKey,
          autovalidateMode: _autovalidate,
          child: ShakeWidget(
            key: _shake,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.sm,
                AppSpace.page,
                AppSpace.xxl,
              ),
              children: [
                const SeedlineStepper(
                  current: 0,
                  steps: [
                    ('Details', Icons.person_outline_rounded),
                    ('Payment', Icons.payments_outlined),
                    ('Done', Icons.check_rounded),
                  ],
                ),
                const SizedBox(height: AppSpace.xl),
                SectionHeader(
                  title: Get.find<AppController>().tr('delivery_details'),
                  subtitle: 'Saved on this phone to fill next time quickly.',
                ),
                const SizedBox(height: AppSpace.lg),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  decoration: InputDecoration(
                    labelText: Get.find<AppController>().tr('name'),
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: Validators.name,
                ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  maxLength: 13,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: InputDecoration(
                    labelText: Get.find<AppController>().tr('mobile_number'),
                    hintText: '98765 43210',
                    helperText: 'We will call you about delivery',
                    prefixIcon: Icon(Icons.phone_outlined),
                    counterText: '',
                  ),
                  validator: Validators.phone,
                ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: _address,
                  maxLines: 3,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  autofillHints: const [AutofillHints.streetAddressLine1],
                  decoration: InputDecoration(
                    labelText: Get.find<AppController>().tr('full_address'),
                    hintText: 'House no, street, area, village or town',
                    prefixIcon: Icon(Icons.home_outlined),
                    alignLabelWithHint: true,
                  ),
                  validator: Validators.address,
                ),
                const SizedBox(height: AppSpace.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _pincode,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        maxLength: 6,
                        autofillHints: const [AutofillHints.postalCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          labelText: Get.find<AppController>().tr('pincode'),
                          prefixIcon: Icon(Icons.pin_drop_outlined),
                          counterText: '',
                          errorMaxLines: 2,
                        ),
                        validator: Validators.pincode,
                      ),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: TextFormField(
                        controller: _landmark,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: Get.find<AppController>().tr('landmark'),
                          prefixIcon: Icon(Icons.flag_outlined),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: _note,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Delivery note (optional)',
                    hintText: 'Call before coming, evening delivery…',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: AppSpace.xxl),
                SectionHeader(
                  title: Get.find<AppController>().tr('payment_method'),
                  subtitle: Get.find<AppController>().tr('choose_pay'),
                ),
                const SizedBox(height: AppSpace.md),
                _PaymentCard(
                  method: PaymentMethod.upi,
                  selected: _method == PaymentMethod.upi,
                  icon: Icons.qr_code_2_rounded,
                  title: 'UPI',
                  subtitle: 'Pay from any UPI app, then attach your payment screenshot.',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _method = PaymentMethod.upi);
                  },
                ),
                const SizedBox(height: AppSpace.md),
                _PaymentCard(
                  method: PaymentMethod.cod,
                  selected: _method == PaymentMethod.cod,
                  icon: Icons.payments_outlined,
                  title: controller.tr('cash_on_delivery'),
                  subtitle: 'Pay cash when your order arrives.',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _method = PaymentMethod.cod);
                  },
                ),
                const SizedBox(height: AppSpace.xl),
                _OrderBill(controller: controller),
                if (controller.cartHasPricePending) ...[
                  const SizedBox(height: AppSpace.md),
                  const NoteBanner(
                    icon: Icons.info_outline_rounded,
                    title: 'Biyyam price to confirm',
                    body: 'Biyyam (rice) pack prices are still indicative. The company will confirm the price with you.',
                    tone: NoteTone.warning,
                  ),
                ],
                const SizedBox(height: AppSpace.lg),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.md,
              AppSpace.page,
              AppSpace.md,
            ),
            decoration: const BoxDecoration(
              color: AppColors.paper,
              border: Border(top: BorderSide(color: AppColors.hairline)),
              boxShadow: AppShadows.bar,
            ),
            child: Row(
              children: [
                Obx(
                  () => Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatInr(controller.total),
                        style: AppText.priceLarge.copyWith(fontSize: 21),
                      ),
                      const Text('Total to pay', style: AppText.caption),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.lg),
                Expanded(
                  child: PressScale(
                    child: FilledButton(
                      onPressed: _placing ? null : _continue,
                      child: _placing
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: AppColors.onDark,
                                  ),
                                ),
                                SizedBox(width: AppSpace.sm),
                                Text('Placing…'),
                              ],
                            )
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _method == PaymentMethod.upi
                                    ? Get.find<AppController>().tr(
                                        'continue_upi',
                                      )
                                    : controller.tr('place_order'),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  final PaymentMethod method;
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _PaymentCard({
    required this.method,
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $subtitle',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: AnimatedContainer(
          duration: motionOf(context, AppMotion.standard),
          curve: AppMotion.curve,
          padding: const EdgeInsets.all(AppSpace.lg),
          decoration: BoxDecoration(
            color: selected ? AppColors.iceDeep : AppColors.paper,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: selected ? AppColors.blue : AppColors.hairline,
              width: selected ? 1.8 : 1,
            ),
            boxShadow: selected ? AppShadows.card : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected ? AppColors.blue : AppColors.iceDeep,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  icon,
                  color: selected ? AppColors.onDark : AppColors.blueDark,
                  size: 24,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.label.copyWith(fontSize: 15.5)),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: AppText.caption.copyWith(
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              AnimatedSwitcher(
                duration: motionOf(context, AppMotion.quick),
                child: Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  key: ValueKey(selected),
                  color: selected ? AppColors.blue : AppColors.textTertiary,
                  size: 24,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderBill extends StatelessWidget {
  final AppController controller;
  const _OrderBill({required this.controller});

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                color: AppColors.blueDark,
                size: 20,
              ),
              const SizedBox(width: AppSpace.sm),
              Text(
                Get.find<AppController>().tr('order_summary'),
                style: AppText.label,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          _row('Subtotal', formatInr(controller.subtotal)),
          const SizedBox(height: AppSpace.sm),
          _row(
            'Delivery',
            controller.deliveryFee == 0
                ? 'FREE'
                : formatInr(controller.deliveryFee),
            valueColor: controller.deliveryFee == 0 ? AppColors.success : null,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.md),
            child: Divider(),
          ),
          _row('Total to pay', formatInr(controller.total), bold: true),
        ],
      ),
    );
  }

  Widget _row(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: bold
                ? AppText.label.copyWith(fontSize: 15.5)
                : AppText.bodyMuted,
          ),
        ),
        Text(
          value,
          style: bold
              ? AppText.price.copyWith(fontSize: 20)
              : AppText.bodyStrong.copyWith(
                  color: valueColor ?? AppColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
        ),
      ],
    );
  }
}

/// UPI step: dynamic QR (exact amount + Order ID) + UPI-app button + UTR.
/// The order stays "Payment Verification Pending" until the company
/// verifies the UTR — the app never marks a payment as done by itself.
class UpiPaymentScreen extends StatefulWidget {
  final String orderId;
  final String? quoteId;
  final int? quoteTotalRupees;
  final CustomerProfile customer;
  final String note;
  const UpiPaymentScreen({
    super.key,
    required this.orderId,
    this.quoteId,
    this.quoteTotalRupees,
    required this.customer,
    this.note = '',
  });

  @override
  State<UpiPaymentScreen> createState() => _UpiPaymentScreenState();
}

class _UpiPaymentScreenState extends State<UpiPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _utr = TextEditingController();
  Uint8List? _screenshotBytes;
  String? _screenshotName;
  bool _placing = false;

  @override
  void dispose() {
    _utr.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _screenshotBytes = bytes;
        _screenshotName = picked.name;
      });
    } catch (_) {
      if (mounted) {
        showAppSnack(context, 'Could not open the gallery. Please try again.');
      }
    }
  }

  Future<void> _submit() async {
    // Screenshot is mandatory for UPI: no screenshot, no order.
    if (_screenshotBytes == null) {
      HapticFeedback.mediumImpact();
      showAppSnack(
        context,
        'Please attach your payment screenshot first. Then place the order.',
      );
      return;
    }
    if (!_formKey.currentState!.validate()) {
      HapticFeedback.mediumImpact();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _placing = true);
    HapticFeedback.mediumImpact();
    // Upload payment screenshot to Supabase Storage (private bucket)
    // so Operations can verify inside the Ops app. Never WhatsApp.
    String? proofPath;
    if (_screenshotBytes != null && widget.quoteId != null) {
      proofPath = await SupabaseService.instance.uploadPaymentProof(
        widget.quoteId!,
        _screenshotBytes!,
      );
      if (proofPath == null) {
        if (!mounted) return;
        setState(() => _placing = false);
        showAppSnack(
          context,
          'Screenshot upload failed. Check internet and tap Submit again. Your order is not placed yet.',
        );
        return;
      }
    }
    final noteParts = [
      if (widget.note.isNotEmpty) widget.note,
      if (proofPath != null) 'Payment screenshot uploaded in app.',
    ];
    final Order order;
    try {
      order = await Get.find<AppController>().placeOrder(
        customer: widget.customer,
        paymentMethod: PaymentMethod.upi,
        utr: _utr.text.trim().toUpperCase(),
        note: noteParts.join('\n'),
        presetId: widget.orderId,
        quoteId: widget.quoteId,
        paymentProofPath: proofPath,
      );
    } on OrderRejectedException catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      showAppSnack(context, e.message);
      return;
    } on OrderNotSubmittedException catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      showAppSnack(context, e.message);
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      appRoute(OrderSuccessScreen(order: order)),
      (route) => route.isFirst,
    );
  }

  Future<void> _placeAsCod() async {
    setState(() => _placing = true);
    final Order order;
    try {
      order = await Get.find<AppController>().placeOrder(
        customer: widget.customer,
        paymentMethod: PaymentMethod.cod,
        note: widget.note,
      );
    } on OrderRejectedException catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      showAppSnack(context, e.message);
      return;
    } on OrderNotSubmittedException catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      showAppSnack(context, e.message);
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      appRoute(OrderSuccessScreen(order: order)),
      (route) => route.isFirst,
    );
  }

  String _referenceText(int total) {
    final b = StringBuffer()
      ..writeln('Mahidhara Farms — order ${widget.orderId}')
      ..writeln('Amount: ${formatInr(total)}')
      ..writeln('Payment: UPI (payment verification pending)');
    if (AppConfig.upiConfigured) {
      b.writeln('UPI ID: ${AppConfig.effectiveUpiId}');
      b.writeln('UPI note: ${widget.orderId}');
    } else {
      b.writeln(
        'UPI is unavailable right now. Please choose Cash on Delivery.',
      );
    }
    return b.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final total = widget.quoteTotalRupees ?? controller.total;
    final configured = AppConfig.upiConfigured;
    final upiUri = UpiService.buildUri(
      vpa: AppConfig.effectiveUpiId,
      payeeName: AppConfig.upiPayeeName,
      amountRupees: total,
      orderId: widget.orderId,
    );
    final reference = _referenceText(total);

    return PopScope(
      canPop: !_placing,
      child: Scaffold(
        backgroundColor: AppColors.ice,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('Pay by UPI'),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.xxl,
            ),
            children: [
              const SeedlineStepper(
                current: 1,
                steps: [
                  ('Details', Icons.person_outline_rounded),
                  ('Payment', Icons.payments_outlined),
                  ('Done', Icons.check_rounded),
                ],
              ),
              const SizedBox(height: AppSpace.xl),
              // Amount hero
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.xl,
                  AppSpace.xl,
                  AppSpace.xl,
                  AppSpace.lg,
                ),
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  boxShadow: AppShadows.raised,
                ),
                child: Column(
                  children: [
                    Text(
                      Get.find<AppController>().tr('amount_to_pay'),
                      style: AppText.overline.copyWith(
                        color: AppColors.skyOnDark,
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      formatInr(total),
                      style: AppText.display.copyWith(
                        color: AppColors.onDark,
                        fontSize: 34,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: AppColors.hairlineOnDark),
                      ),
                      child: Text(
                        'Order ID · ${widget.orderId}',
                        style: AppText.caption.copyWith(
                          color: AppColors.onDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              if (!configured) ...[
                const NoteBanner(
                  icon: Icons.info_outline_rounded,
                  title: 'UPI ID not set yet',
                  body: 'UPI is unavailable right now. Please choose Cash on Delivery.',
                  tone: NoteTone.warning,
                ),
                const SizedBox(height: AppSpace.md),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: reference),
                          );
                          if (context.mounted) {
                            showAppSnack(context, 'Order reference copied');
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copy reference'),
                      ),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        onPressed: () => Share.share(reference),
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                        label: const Text('Share'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.md),
                OutlinedButton.icon(
                  onPressed: _placing ? null : _placeAsCod,
                  icon: const Icon(Icons.payments_outlined, size: 20),
                  label: Text(Get.find<AppController>().tr('order_cash')),
                ),
              ] else ...[
                FilledButton.icon(
                  onPressed: () async {
                    final ok = await UpiService.openUpiApp(upiUri);
                    if (!ok && context.mounted) {
                      showAppSnack(
                        context,
                        'No UPI app opened. Scan the QR from another phone, or copy the payment details.',
                      );
                    }
                  },
                  icon: const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 20,
                  ),
                  label: const Text('Pay via UPI app'),
                ),
                const SizedBox(height: AppSpace.sm),
                const Text(
                  'Best on this phone — the amount and Order ID are filled in.',
                  textAlign: TextAlign.center,
                  style: AppText.caption,
                ),
                const SizedBox(height: AppSpace.lg),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'or scan from another phone',
                        style: AppText.caption.copyWith(fontSize: 11.5),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: AppSpace.lg),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 292),
                    child: SurfaceCard(
                      radius: AppRadius.xl,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.lg,
                        AppSpace.lg,
                        AppSpace.md,
                      ),
                      borderColor: AppColors.hairlineStrong,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      Get.find<AppController>().tr(
                                        'scan_to_pay',
                                      ),
                                      style: AppText.overline.copyWith(
                                        color: AppColors.blueDark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      formatInr(total),
                                      style: AppText.price.copyWith(
                                        fontSize: 20,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const BrandMark(size: 30),
                            ],
                          ),
                          const SizedBox(height: AppSpace.md),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.paper,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(color: AppColors.hairline),
                            ),
                            child: QrImageView(
                              data: upiUri,
                              size: 196,
                              backgroundColor: AppColors.paper,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: AppColors.ink,
                              ),
                              dataModuleStyle: const QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.square,
                                color: AppColors.ink,
                              ),
                              semanticsLabel:
                                  'UPI payment QR code for order ${widget.orderId}, amount ${formatInr(total)}',
                            ),
                          ),
                          const SizedBox(height: AppSpace.md),
                          Text(
                            'Note: ${widget.orderId}',
                            style: AppText.caption,
                          ),
                          const SizedBox(height: AppSpace.md),
                          const Text('Tap to pay', style: AppText.label),
                          const SizedBox(height: AppSpace.sm),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final appBtn in const [
                                ('Google Pay', 'gpay://upi/pay'),
                                ('PhonePe', 'phonepe://pay'),
                                ('Paytm', 'paytmmp://pay'),
                                ('Any UPI app', 'upi://pay'),
                              ])
                                FilledButton.tonal(
                                  onPressed: () async {
                                    final q = upiUri.split('?').last;
                                    final ok = await UpiService.openUpiApp(
                                      '${appBtn.$2}?$q',
                                    );
                                    if (!ok && context.mounted) {
                                      showAppSnack(
                                        context,
                                        '${appBtn.$1} not found. Scan the QR code.',
                                      );
                                    }
                                  },
                                  child: Text(appBtn.$1),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpace.sm),
                          InkWell(
                            onTap: () async {
                              await Clipboard.setData(
                                ClipboardData(text: AppConfig.effectiveUpiId),
                              );
                              if (context.mounted) {
                                showAppSnack(context, 'UPI ID copied');
                              }
                            },
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      AppConfig.effectiveUpiId,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.label.copyWith(
                                        color: AppColors.blueDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.copy_rounded,
                                    size: 15,
                                    color: AppColors.blueDark,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: reference));
                    if (context.mounted) {
                      showAppSnack(context, 'Payment details copied');
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Copy payment details'),
                ),
              ],
              const SizedBox(height: AppSpace.xl),
              SectionHeader(
                eyebrow: 'After paying',
                title: Get.find<AppController>().tr('attach_screenshot'),
                subtitle: 'Attach screenshot. Then tap the green button below.',
              ),
              const SizedBox(height: AppSpace.md),
              TextFormField(
                controller: _utr,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'UTR / Transaction ID (optional)',
                  hintText: 'e.g. 402812345678',
                  helperText: 'Shown in your UPI app after payment',
                  prefixIcon: Icon(Icons.receipt_long_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? null : Validators.utr(v),
              ),
              const SizedBox(height: AppSpace.md),
              OutlinedButton.icon(
                onPressed: _pickScreenshot,
                icon: const Icon(Icons.image_outlined, size: 19),
                label: Text(
                  _screenshotName == null
                      ? Get.find<AppController>().tr('attach_screenshot')
                      : 'Screenshot: $_screenshotName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_screenshotBytes != null) ...[
                const SizedBox(height: AppSpace.md),
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: Image.memory(
                        _screenshotBytes!,
                        height: 320,
                        width: double.infinity,
                        fit: BoxFit.contain,
                        cacheWidth: 1080,
                      ),
                    ),
                    Positioned(
                      right: AppSpace.sm,
                      top: AppSpace.sm,
                      child: Material(
                        color: AppColors.ink.withValues(alpha: 0.85),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: Get.find<AppController>().tr(
                            'remove_screenshot',
                          ),
                          onPressed: () => setState(() {
                            _screenshotBytes = null;
                            _screenshotName = null;
                          }),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.onDark,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                const Text(
                  'Screenshot attached. Now tap the green button below.',
                  style: AppText.caption,
                ),
              ],
              const SizedBox(height: AppSpace.xl),
              PressScale(
                child: FilledButton(
                  onPressed: (_placing || _screenshotBytes == null)
                      ? null
                      : _submit,
                  child: _placing
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppColors.onDark,
                              ),
                            ),
                            SizedBox(width: AppSpace.sm),
                            Text('Placing…'),
                          ],
                        )
                      : Text(
                          _screenshotBytes == null
                              ? 'Attach screenshot to place order'
                              : Get.find<AppController>().tr('i_have_paid'),
                        ),
                ),
              ),
              const SizedBox(height: AppSpace.md),
              const Text(
                'We will confirm your order after checking the payment.',
                textAlign: TextAlign.center,
                style: AppText.caption,
              ),
              const SizedBox(height: AppSpace.lg),
            ],
          ),
        ),
      ),
    );
  }
}

class OrderSuccessScreen extends StatefulWidget {
  final Order order;
  const OrderSuccessScreen({super.key, required this.order});

  @override
  State<OrderSuccessScreen> createState() => _OrderSuccessScreenState();
}

class _OrderSuccessScreenState extends State<OrderSuccessScreen> {
  int? _nextTab;
  // Owner decision 2026-12-30: placing an order must NOT open or send
  // a WhatsApp message by itself. WhatsApp/Call are buttons the
  // customer taps only if they want help.

  /// Leaves the success screen on the shell tab the button promised.
  /// The pop callback below runs after this, so it must not reset the tab.
  void _leaveTo(int tab) {
    _nextTab = tab;
    Get.find<AppController>().tabIndex.value = tab;
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final order = widget.order;
    final isUpi = order.paymentMethod == PaymentMethod.upi;
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) controller.tabIndex.value = _nextTab ?? 0;
      },
      child: Scaffold(
        backgroundColor: AppColors.ice,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              decoration: const BoxDecoration(gradient: AppGradients.wash),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.xl,
                    AppSpace.lg,
                    AppSpace.xl,
                    AppSpace.xxl,
                  ),
                  child: Column(
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: LeafLogo(height: 22, light: true),
                      ),
                      const SizedBox(height: AppSpace.xl),
                      LeafBurst(
                        size: 188,
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: const BoxDecoration(
                            color: AppColors.paper,
                            shape: BoxShape.circle,
                            boxShadow: AppShadows.raised,
                          ),
                          alignment: Alignment.center,
                          child: const BrandMark(size: 66),
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      Text(
                        'Order placed',
                        textAlign: TextAlign.center,
                        style: AppText.display.copyWith(
                          color: AppColors.textPrimary,
                          fontSize: 30,
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.paper,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: AppColors.hairlineStrong),
                          boxShadow: AppShadows.tile,
                        ),
                        child: Text(
                          'Order ID · ${order.id}',
                          style: AppText.label.copyWith(
                            color: AppColors.blueDeep,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      StatusChip(status: order.displayStatus),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.xl,
                AppSpace.page,
                AppSpace.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    eyebrow: 'What happens next',
                    title: 'We will confirm your order.',
                  ),
                  const SizedBox(height: AppSpace.md),
                  SurfaceCard(
                    child: Column(
                      children: [
                        const _NextStep(
                          number: '1',
                          icon: Icons.receipt_long_outlined,
                          title: 'Order received',
                          body: 'Your order is saved. You do not need to send anything.',
                        ),
                        const Divider(height: AppSpace.xl),
                        _NextStep(
                          number: '2',
                          icon: Icons.verified_outlined,
                          title: 'We confirm your order',
                          body: isUpi
                              ? 'We check your payment screenshot and confirm your order.'
                              : 'We check your order and confirm it with you.',
                        ),
                        const Divider(height: AppSpace.xl),
                        _NextStep(
                          number: '3',
                          icon: isUpi
                              ? Icons.local_shipping_outlined
                              : Icons.payments_outlined,
                          title: isUpi ? 'It reaches you' : 'Pay on delivery',
                          body: isUpi
                              ? 'Once confirmed, your order is delivered. Delivery is FREE.'
                              : 'Pay cash when your order arrives. Delivery is FREE.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  SurfaceCard(
                    child: Column(
                      children: [
                        _SummaryRow(
                          label: 'Total',
                          value: formatInr(order.total),
                          bold: true,
                        ),
                        const SizedBox(height: AppSpace.sm),
                        _SummaryRow(
                          label: 'Payment',
                          value: order.paymentMethod.label,
                        ),
                        if (order.utr != null) ...[
                          const SizedBox(height: AppSpace.sm),
                          _SummaryRow(label: 'UTR', value: order.utr!),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        order.isServerSaved
                            ? Icons.cloud_done_outlined
                            : Icons.phone_android_outlined,
                        size: 18,
                        color: AppColors.blueDark,
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Text(
                          order.isServerSaved
                              ? 'Saved in the Mahidhara Farms system'
                              : 'Saved on this phone. Please call customer support so we can confirm it.',
                          style: AppText.caption.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xl),
                  const SizedBox(height: AppSpace.md),
                  WithdrawOrderButton(order: order),
                  const SizedBox(height: AppSpace.sm),
                  OutlinedButton(
                    onPressed: () => _leaveTo(3),
                    child: Text(Get.find<AppController>().tr('view_orders')),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  const Center(
                    child: Text('mahidharafarms.com', style: AppText.caption),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Center(
                    child: TextButton(
                      onPressed: () => _leaveTo(0),
                      child: const Text('Continue shopping'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextStep extends StatelessWidget {
  final String number;
  final IconData icon;
  final String title;
  final String body;
  const _NextStep({
    required this.number,
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.iceDeep,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: AppColors.blueDark,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 17, color: AppColors.blueDark),
                  const SizedBox(width: 6),
                  Expanded(child: Text(title, style: AppText.label)),
                ],
              ),
              const SizedBox(height: 3),
              Text(body, style: AppText.bodyMuted),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 84, child: Text(label, style: AppText.bodyMuted)),
        Expanded(
          child: Text(
            value,
            style: bold
                ? AppText.price.copyWith(fontSize: 18)
                : AppText.bodyStrong.copyWith(fontSize: 14.5),
          ),
        ),
      ],
    );
  }
}
