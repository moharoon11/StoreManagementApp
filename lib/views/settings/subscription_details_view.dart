import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';
import '../../utils/date_time_format.dart';

/// Displays the store's active subscription details from
/// `GET /api/subscription/status` with start/end dates and a live countdown.
class SubscriptionDetailsView extends StatefulWidget {
  const SubscriptionDetailsView({super.key});

  @override
  State<SubscriptionDetailsView> createState() =>
      _SubscriptionDetailsViewState();
}

class _SubscriptionDetailsViewState extends State<SubscriptionDetailsView> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _status;
  Timer? _ticker;
  DateTime _nowUtc = DateTime.now().toUtc();

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _nowUtc = DateTime.now().toUtc());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ApiService.get(ApiConfig.subscriptionStatus);
      if (!mounted) return;
      final data = response is Map ? response['data'] : null;
      setState(() {
        _status = data is Map ? Map<String, dynamic>.from(data) : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _loading = false;
      });
    }
  }

  DateTime? _parseUtc(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    final hasZone =
        text.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(text);
    final parsed = DateTime.tryParse(hasZone ? text : '${text}Z');
    return parsed?.toUtc();
  }

  String _formatPeriod(String? raw) {
    return switch (raw) {
      'trial' => 'Free Trial',
      'three_month' => '3 Months Plan',
      'six_month' => '6 Months Plan',
      'one_year' => '1 Year Plan',
      final value? when value.isNotEmpty => value
          .split('_')
          .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' '),
      _ => 'Store Subscription',
    };
  }

  String _formatStatus(String raw) {
    return switch (raw.toLowerCase()) {
      'active' => 'Active',
      'trialing' => 'Trial',
      'grace' => 'Grace Period',
      'none' => 'No Active Plan',
      final other when other.isNotEmpty =>
        '${other[0].toUpperCase()}${other.substring(1)}',
      _ => 'Unknown',
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Subscription'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _loadStatus,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 40,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: _loadStatus,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final status = _status ?? const <String, dynamic>{};

    final rawStatus = (status['status'] ?? 'none').toString();
    final hasAccess =
        status['has_access'] == true || status['has_access'] == 1;
    final billingPeriod = _formatPeriod(status['billing_period']?.toString());
    final startsUtc = _parseUtc(status['starts_utc']);
    final endsUtc = _parseUtc(status['ends_utc']);
    final graceEndsUtc = _parseUtc(status['grace_ends_utc']);

    final effectiveEndUtc =
        rawStatus.toLowerCase() == 'grace' && graceEndsUtc != null
            ? graceEndsUtc
            : endsUtc;

    final remaining = effectiveEndUtc != null
        ? effectiveEndUtc.difference(_nowUtc)
        : Duration.zero;
    final isPositiveRemaining = !remaining.isNegative && remaining.inSeconds > 0;
    final safeRemaining = isPositiveRemaining ? remaining : Duration.zero;

    double progress = 0;
    if (startsUtc != null &&
        effectiveEndUtc != null &&
        effectiveEndUtc.isAfter(startsUtc)) {
      final totalSeconds = effectiveEndUtc.difference(startsUtc).inSeconds;
      final elapsedSeconds = _nowUtc.difference(startsUtc).inSeconds;
      if (totalSeconds > 0) {
        progress = (elapsedSeconds / totalSeconds).clamp(0.0, 1.0);
      }
    }

    final statusColor = hasAccess ? scheme.secondary : scheme.error;

    return RefreshIndicator(
      onRefresh: _loadStatus,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant),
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
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.workspace_premium_outlined,
                        color: scheme.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            billingPeriod,
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hasAccess
                                ? 'Your store access is active'
                                : 'Subscription expired or inactive',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _formatStatus(rawStatus),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                if (effectiveEndUtc != null) ...[
                  const SizedBox(height: 20),
                  Divider(height: 1, color: scheme.outlineVariant),
                  const SizedBox(height: 16),
                  Text(
                    isPositiveRemaining
                        ? 'TIME REMAINING'
                        : 'SUBSCRIPTION ENDED',
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _CountdownGrid(remaining: safeRemaining),
                  if (startsUtc != null) ...[
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: scheme.primaryContainer,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(scheme.primary),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                _DetailRow(
                  icon: Icons.event_available_outlined,
                  label: 'Purchased / Started on',
                  value: startsUtc != null
                      ? formatPhoneDateTime(startsUtc.toIso8601String())
                      : 'Not available',
                ),
                Divider(height: 1, indent: 52, color: scheme.outlineVariant),
                _DetailRow(
                  icon: Icons.event_busy_outlined,
                  label: rawStatus.toLowerCase() == 'grace' &&
                          graceEndsUtc != null
                      ? 'Grace period ends on'
                      : 'Ends on',
                  value: effectiveEndUtc != null
                      ? formatPhoneDateTime(effectiveEndUtc.toIso8601String())
                      : 'Not available',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownGrid extends StatelessWidget {
  const _CountdownGrid({required this.remaining});

  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final days = remaining.inDays;
    final hours = remaining.inHours.remainder(24);
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);

    return Row(
      children: [
        Expanded(child: _TimeUnitBox(value: '$days', label: 'Days')),
        const SizedBox(width: 8),
        Expanded(
          child: _TimeUnitBox(
            value: hours.toString().padLeft(2, '0'),
            label: 'Hours',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _TimeUnitBox(
            value: minutes.toString().padLeft(2, '0'),
            label: 'Mins',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _TimeUnitBox(
            value: seconds.toString().padLeft(2, '0'),
            label: 'Secs',
          ),
        ),
      ],
    );
  }
}

class _TimeUnitBox extends StatelessWidget {
  const _TimeUnitBox({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
