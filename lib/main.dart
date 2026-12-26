import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/app_provider.dart';
import 'views/auth/login_view.dart';
import 'views/auth/welcome_view.dart';
import 'views/subscription/subscription_view.dart';
import 'views/store/store_profile_view.dart';
import 'widgets/responsive_layout.dart';
import 'widgets/app_splash.dart';
import 'theme/app_theme.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final hasSeenWelcome = await StorageService.hasSeenWelcome();
  runApp(StoreManagementApp(hasSeenWelcomeInitially: hasSeenWelcome));
}

class StoreManagementApp extends StatelessWidget {
  const StoreManagementApp({super.key, required this.hasSeenWelcomeInitially});

  final bool hasSeenWelcomeInitially;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppProvider(
        hasSeenWelcomeInitially: hasSeenWelcomeInitially,
      ),
      child: Consumer<AppProvider>(
        builder: (context, provider, _) {
          return MaterialApp(
            title: 'SuperBill',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(
              style: provider.themeStyle,
              primaryColor: provider.primaryColor,
              secondaryColor: provider.secondaryColor,
            ),
            home: BackPressExitScope(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 520),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: provider.isBootstrapping
                    ? provider.shouldShowStartupSplash
                        ? const AppSplash(key: ValueKey('splash'))
                        : const SizedBox.expand(key: ValueKey('warm-start'))
                    : provider.isAuthenticated
                        ? provider.hasCompletedStoreSetup
                            ? provider.hasSubscriptionAccess ||
                                    provider.hasEverSubscribed
                                ? const ResponsiveLayout(key: ValueKey('app'))
                                : const SubscriptionView(
                                    key: ValueKey('subscription'))
                            : provider.hasSubscriptionAccess
                                ? const StoreProfileView(
                                    key: ValueKey('store-setup'),
                                    setupRequired: true,
                                  )
                                : const SubscriptionView(
                                    key: ValueKey('subscription'))
                        : provider.hasSeenWelcome
                            ? const LoginView(key: ValueKey('auth'))
                            : const WelcomeView(key: ValueKey('welcome')),
              ),
            ),
          );
        },
      ),
    );
  }
}

class BackPressExitScope extends StatefulWidget {
  const BackPressExitScope({super.key, required this.child});

  final Widget child;

  @override
  State<BackPressExitScope> createState() => _BackPressExitScopeState();
}

class _BackPressExitScopeState extends State<BackPressExitScope> {
  static const _backPressWindow = Duration(seconds: 2);
  DateTime? _lastBackPress;

  void _handleBackPress() {
    final now = DateTime.now();
    final pressedRecently = _lastBackPress != null &&
        now.difference(_lastBackPress!) <= _backPressWindow;

    if (pressedRecently) {
      SystemNavigator.pop();
      return;
    }

    _lastBackPress = now;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit'),
          duration: _backPressWindow,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBackPress();
      },
      child: widget.child,
    );
  }
}
