import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';

const subscriptionEndedMessage =
    'Your subscription has ended. Renew your plan to make changes to your store.';

bool requireActiveSubscription(BuildContext context) {
  if (context.read<AppProvider>().hasSubscriptionAccess) return true;

  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(content: Text(subscriptionEndedMessage)),
    );
  return false;
}
