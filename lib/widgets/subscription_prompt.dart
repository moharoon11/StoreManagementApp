import 'package:flutter/material.dart';

import '../views/subscription/subscription_view.dart';

/// Shared navigator key used to surface global dialogs (e.g. subscription expiry
/// on 402 responses) without forcing navigation away from the workspace.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

bool _isSubscriptionDialogOpen = false;

/// Displays a professional modal prompt when a write operation is blocked
/// because the store's subscription has ended.
Future<void> showSubscriptionEndedDialog(BuildContext? context) async {
  final targetContext = context ?? appNavigatorKey.currentContext;
  if (targetContext == null || !targetContext.mounted) return;
  if (_isSubscriptionDialogOpen) return;

  _isSubscriptionDialogOpen = true;
  try {
    final shouldRenew = await showDialog<bool>(
      context: targetContext,
      builder: (dialogContext) {
        final scheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          icon: Icon(
            Icons.workspace_premium_outlined,
            color: scheme.error,
            size: 30,
          ),
          title: const Text('Subscription ended'),
          content: const Text(
            'Your subscription plan has expired. You still have full read-only access to view your past invoices, payments, products, and reports.\n\nRenew your subscription to add, edit, or bill items again.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Renew plan'),
            ),
          ],
        );
      },
    );

    if (shouldRenew == true && targetContext.mounted) {
      await Navigator.of(targetContext).push(
        MaterialPageRoute(builder: (_) => const SubscriptionView()),
      );
    }
  } finally {
    _isSubscriptionDialogOpen = false;
  }
}
