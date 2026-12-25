import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../config/api_config.dart';
import '../../providers/app_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/superbill_logo.dart';
import 'package:provider/provider.dart';

class SubscriptionView extends StatefulWidget {
  const SubscriptionView({super.key});
  @override
  State<SubscriptionView> createState() => _SubscriptionViewState();
}

class _SubscriptionViewState extends State<SubscriptionView> {
  late final Razorpay _razorpay;
  Map<String, dynamic>? _plan;
  bool _loading = true;
  bool _working = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET,
          (_) => _setError('External wallet payment was not completed.'));
    _loadPlan();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _loadPlan() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final response = await ApiService.get(ApiConfig.subscriptionOptions);
      final data = response is Map ? response['data'] : null;
      if (data is Map) {
        _plan = Map<String, dynamic>.from(data);
      } else {
        throw Exception('Plans are unavailable right now. Please try again.');
      }
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _begin(String period, {bool trial = false, int? optionId}) async {
    if (_working) return;
    final appProvider = context.read<AppProvider>();
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final response = await ApiService.post(ApiConfig.subscriptionStart, {
        'billingPeriod': trial ? 'trial' : period,
        'planOptionId': optionId,
        'startTrial': trial,
        'idempotencyKey': _newIdempotencyKey(),
      });
      final data = response is Map ? response['data'] : null;
      if (data is! Map) {
        throw Exception(
            'The subscription server returned an invalid response.');
      }
      if (data['status'] == 'trialing') {
        await appProvider.refreshSubscriptionStatus();
        _returnToWorkspaceIfRenewed(appProvider);
        return;
      }
      final orderId = data['orderId']?.toString();
      final key = data['keyId']?.toString();
      final paymentId = data['paymentId']?.toString();
      if ([orderId, key, paymentId].any((v) => v == null || v.isEmpty)) {
        throw Exception('The payment order is incomplete.');
      }
      _pendingPaymentId = paymentId;
      _pendingOrderId = orderId;
      _razorpay.open({
        'key': key,
        'amount': data['amountMinor'],
        'currency': data['currency'],
        'order_id': orderId,
        'name': 'SuperBill Subscription',
        'description': trial ? 'Free trial' : 'Store management subscription',
        'notes': {'platformPaymentId': paymentId},
        'retry': {'enabled': true, 'max_count': 2},
      });
    } catch (e) {
      _setError(e.toString().replaceFirst('Exception: ', ''));
      if (mounted) setState(() => _working = false);
    }
  }

  String? _pendingPaymentId;
  String? _pendingOrderId;

  Future<void> _onPaymentSuccess(PaymentSuccessResponse payment) async {
    final appProvider = context.read<AppProvider>();
    try {
      final response = await ApiService.post(ApiConfig.subscriptionVerify, {
        'paymentId': _pendingPaymentId,
        'orderId': _pendingOrderId,
        'razorpayPaymentId': payment.paymentId,
        'signature': payment.signature,
      });
      if (response is! Map || response['success'] != true) {
        throw Exception('Server could not confirm the captured payment.');
      }
      await appProvider.refreshSubscriptionStatus();
      _returnToWorkspaceIfRenewed(appProvider);
    } catch (e) {
      _setError(
          'Payment was submitted, but server confirmation is pending. ${e.toString().replaceFirst('Exception: ', '')}');
    }
    if (mounted) setState(() => _working = false);
  }

  Future<void> _onPaymentError(PaymentFailureResponse response) async {
    final paymentId = _pendingPaymentId;
    final orderId = _pendingOrderId;
    if (paymentId != null && orderId != null) {
      try {
        await ApiService.post(ApiConfig.subscriptionFailure, {
          'paymentId': paymentId,
          'orderId': orderId,
        });
      } catch (_) {
        // The platform expires abandoned pending orders after 30 minutes.
      }
    }
    _setError(response.message?.trim().isNotEmpty == true
        ? response.message!
        : 'Payment was not completed.');
    if (mounted) setState(() => _working = false);
  }

  void _setError(String message) {
    if (mounted) setState(() => _error = message);
  }

  void _returnToWorkspaceIfRenewed(AppProvider appProvider) {
    if (appProvider.hasSubscriptionAccess &&
        mounted &&
        Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  String _newIdempotencyKey() {
    final random = Random.secure();
    return 'flutter-${DateTime.now().toUtc().microsecondsSinceEpoch}-${List.generate(16, (_) => random.nextInt(16).toRadixString(16)).join()}';
  }

  String _price(int minor, String currency) {
    final amount = minor / 100;
    final formatted = amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return currency.toUpperCase() == 'INR'
        ? '₹$formatted'
        : '$currency $formatted';
  }

  Widget _benefit(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: Colors.white.withValues(alpha: .22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF9FF0D4)),
          const SizedBox(width: 7),
          Text(label,
              style: const TextStyle(color: Colors.white, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _planCard({
    required int optionId,
    required String period,
    required String title,
    required int durationSeconds,
    required int minor,
    required String currency,
    String? badge,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final featured = badge == 'Most popular';
    final accent = featured ? scheme.primary : scheme.onSurface;
    final monthlyMinor = (minor * 30 / (durationSeconds / 86400)).round();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: featured ? scheme.primaryContainer : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: featured ? scheme.primary : scheme.outlineVariant,
          width: featured ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  featured
                      ? Icons.auto_awesome_rounded
                      : Icons.calendar_month_rounded,
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF171A1F),
                        )),
              ),
              if (badge != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(badge,
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      )),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(_price(minor, currency),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: const Color(0xFF171A1F),
                    fontWeight: FontWeight.w800,
                  )),
          const SizedBox(height: 3),
          Text(
              durationSeconds < 86400
                  ? 'Short test access for $title'
                  : 'About ${_price(monthlyMinor, currency)} per month',
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(Icons.check_circle_rounded, size: 17, color: accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text('Full access for $title · one payment',
                    style: const TextStyle(
                        color: Color(0xFF4B5563), fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 17),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _working ? null : () => _begin(period, optionId: optionId),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('Choose this plan'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appProvider = context.watch<AppProvider>();
    final navigator = Navigator.of(context);
    final canPop = navigator.canPop();
    final plan = _plan ?? const <String, dynamic>{};
    final currency = plan['currency']?.toString() ?? 'INR';
    final trialDays = (plan['trial_days'] as num?)?.toInt() ?? 0;
    final rawPricing = plan['pricing_json'];
    List<Map<String, dynamic>> options = [];
    if (rawPricing is String) {
      try {
        final decoded = jsonDecode(rawPricing);
        if (decoded is List) {
          options = decoded
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
      } catch (_) {
        options = [];
      }
    } else if (rawPricing is List) {
      options = rawPricing
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    options.sort((a, b) =>
        ((a['sortOrder'] ?? a['sort_order'] ?? 0) as num)
            .compareTo((b['sortOrder'] ?? b['sort_order'] ?? 0) as num));
    final activeOptions = options.where((option) {
      final active = option['active'] != false;
      final amount = (option['amountMinor'] ?? option['amount_minor'] ?? 0) as num;
      return active && amount > 0;
    }).toList();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: canPop || appProvider.isAuthenticated
          ? AppBar(
              title: const Text('Subscription plan'),
              leading: IconButton(
                tooltip: canPop ? 'Back' : 'Return to login',
                onPressed: () {
                  if (canPop) {
                    navigator.pop();
                  } else {
                    appProvider.logout();
                  }
                },
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .15),
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SuperBillLogo(size: 20),
                                  SizedBox(width: 8),
                                  Text('SUPERBILL',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.2)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 25),
                            Text('Make every sale\ncount.',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineLarge
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      height: 1.08,
                                    )),
                            const SizedBox(height: 10),
                            const Text(
                              'One simple workspace to sell, stay on top of stock, and understand your business.',
                              style: TextStyle(
                                  color: Color(0xFFFCE7F3),
                                  fontSize: 14,
                                  height: 1.5),
                            ),
                            const SizedBox(height: 21),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                _benefit(Icons.point_of_sale_rounded,
                                    'Fast billing'),
                                _benefit(
                                    Icons.inventory_2_rounded, 'Stock control'),
                                _benefit(
                                    Icons.insights_rounded, 'Clear insights'),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (trialDays > 0) ...[
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF5E7),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: const Color(0xFFF7D7A7)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.card_giftcard_rounded,
                                  color: Color(0xFFC66B12), size: 26),
                              const SizedBox(height: 7),
                              Text('Try SuperBill for $trialDays days',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 4),
                              const Text(
                                  'Explore the workspace before choosing a plan.',
                                  style: TextStyle(color: Color(0xFF735C42))),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _working
                                    ? null
                                    : () => _begin('trial', trial: true),
                                icon: const Icon(Icons.arrow_forward_rounded),
                                label: Text('Start $trialDays-day free trial'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      Text('Choose your pace',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                color: const Color(0xFF171A1F),
                                fontWeight: FontWeight.w800,
                              )),
                      const SizedBox(height: 5),
                      const Text(
                        'Every plan includes the same tools. Pay once for the term you choose; no automatic renewal.',
                        style: TextStyle(color: Color(0xFF6B7280), height: 1.4),
                      ),
                      const SizedBox(height: 18),
                      for (final option in activeOptions)
                        _planCard(
                          optionId: ((option['id'] ?? 0) as num).toInt(),
                          period: option['code']?.toString() ?? '',
                          title: option['displayName']?.toString() ??
                              option['display_name']?.toString() ??
                              'Subscription plan',
                          durationSeconds: ((option['durationSeconds'] ??
                                      option['duration_seconds'] ??
                                      ((option['durationDays'] ??
                                                  option['duration_days'] ??
                                                  30) as num) *
                                              86400) as num)
                                  .toInt(),
                          minor: ((option['amountMinor'] ??
                                      option['amount_minor'] ??
                                      0) as num)
                                  .toInt(),
                          currency: option['currency']?.toString() ?? currency,
                          badge: option['sortOrder'] == 1 ? 'Most popular' : null,
                        ),
                      if (_plan == null || activeOptions.isEmpty)
                        OutlinedButton.icon(
                          onPressed: _loadPlan,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Plans unavailable · Try again'),
                        ),
                      if (_working)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(_error!,
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error),
                              textAlign: TextAlign.center),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
