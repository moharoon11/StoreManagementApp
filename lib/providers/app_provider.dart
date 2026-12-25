import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/api_service.dart';
import '../services/favourite_service.dart';
import '../services/storage_service.dart';
import '../config/api_config.dart';
import '../theme/app_theme.dart';
import '../utils/date_time_format.dart';
import '../utils/quantity_utils.dart';

class AppProvider extends ChangeNotifier with WidgetsBindingObserver {
  static final RegExp _validUsernamePattern = RegExp(r'^[A-Za-z0-9._]+$');

  bool _isBootstrapping = true;
  bool get isBootstrapping => _isBootstrapping;

  bool _isAuthenticated = false;
  bool get isAuthenticated => _isAuthenticated;

  bool _hasCompletedStoreSetup = false;
  bool get hasCompletedStoreSetup => _hasCompletedStoreSetup;

  bool _hasSubscriptionAccess = false;
  bool get hasSubscriptionAccess => _hasSubscriptionAccess;

  bool _hasEverSubscribed = false;
  bool get hasEverSubscribed => _hasEverSubscribed;

  bool _hasSeenWelcome = false;
  bool get hasSeenWelcome => _hasSeenWelcome;

  /// Existing users should return directly to their cached workspace while
  /// authentication and account status are checked in the background.
  bool get shouldShowStartupSplash => !_hasSeenWelcome;

  String _username = '';
  String get username => _username;

  String _storeName = '';
  String get storeName => _storeName;

  String _storeLogoUrl = '';
  String get storeLogoUrl => _storeLogoUrl;

  String _storePhone = '';
  String get storePhone => _storePhone;

  AppThemeStyle _themeStyle = AppThemeStyle.light;
  AppThemeStyle get themeStyle => _themeStyle;

  Color _primaryColor = AppThemePresets.defaultPrimary;
  Color get primaryColor => _primaryColor;

  Color _secondaryColor = AppThemePresets.defaultSecondary;
  Color get secondaryColor => _secondaryColor;

  int _selectedNavIndex = 0;
  int get selectedNavIndex => _selectedNavIndex;

  final List<int> _navHistory = <int>[];
  bool get canGoBack => _selectedNavIndex != 0 || _navHistory.isNotEmpty;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  final Set<int> _favouriteProductIds = <int>{};
  final Map<int, bool> _pendingFavouriteOperations = <int, bool>{};
  bool _isSyncingFavourites = false;
  Set<int> get favouriteProductIds => Set.unmodifiable(_favouriteProductIds);
  bool isFavourite(int productId) => _favouriteProductIds.contains(productId);

  // Cart State for Billing / POS
  final Map<int, Map<String, dynamic>> _cartItems =
      {}; // productId -> {product, quantity}
  Map<int, Map<String, dynamic>> get cartItems => _cartItems;

  double get cartTotal {
    double total = 0.0;
    _cartItems.forEach((key, item) {
      final price = (item['product']['sellingPrice'] as num).toDouble();
      final qty = quantityValue(item['quantity']);
      total += price * qty;
    });
    return total;
  }

  double get cartCount {
    double count = 0;
    _cartItems.forEach((key, item) {
      count += quantityValue(item['quantity']);
    });
    return count;
  }

  AppProvider({bool hasSeenWelcomeInitially = false})
      : _hasSeenWelcome = hasSeenWelcomeInitially {
    WidgetsBinding.instance.addObserver(this);
    checkAuth();
    ApiService.onUnauthorized = () {
      logout(revokeRemote: false);
    };
    ApiService.onSubscriptionRequired = () {
      _hasSubscriptionAccess = false;
      _returnToDashboardIfSellSelected();
      unawaited(_persistStartupState());
      notifyListeners();
    };
    ApiService.canWrite = () {
      if (!_isAuthenticated || _hasSubscriptionAccess) return true;
      return false;
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _isAuthenticated &&
        !_isBootstrapping) {
      unawaited(_refreshAccountStatus());
      unawaited(_refreshFavouritesFromServer());
    }
  }

  Future<void> checkAuth() async {
    try {
      final offsetMinutes = await StorageService.getServerNowOffsetMinutes();
      ApiTimeConfig.serverNowOffset = Duration(minutes: offsetMinutes);
      final themePrefs = await StorageService.getThemePreferences();
      _themeStyle = AppThemeStyle.fromName(themePrefs['style'] as String?);
      final savedPrimary = themePrefs['primaryColor'];
      if (savedPrimary is int) _primaryColor = Color(savedPrimary);
      final savedSecondary = themePrefs['secondaryColor'];
      if (savedSecondary is int) _secondaryColor = Color(savedSecondary);

      _hasSeenWelcome = await StorageService.hasSeenWelcome();
      final token = await StorageService.getToken();
      if (token != null && token.isNotEmpty) {
        final tokenExpired = await StorageService.isTokenExpired();
        final refreshToken = await StorageService.getRefreshToken();
        final canRestoreSession =
            !tokenExpired || (refreshToken?.isNotEmpty ?? false);

        if (canRestoreSession) {
          _username = (await StorageService.getUsername()) ?? '';
          _favouriteProductIds
            ..clear()
            ..addAll(await StorageService.getFavouriteProductIds());
          _pendingFavouriteOperations
            ..clear()
            ..addAll(await StorageService.getFavouriteSyncOperations());

          final userId = await StorageService.getUserId();
          final cachedState = userId == null
              ? null
              : await StorageService.getStartupState(userId);

          if (cachedState != null) {
            _applyStartupState(cachedState);
            _isAuthenticated = true;
            unawaited(_refreshAfterWarmStart(
              accessTokenExpired: tokenExpired,
            ));
            unawaited(_refreshFavouritesFromServer());
            return;
          }

          if (tokenExpired && !await ApiService.refreshAccessToken()) {
            await StorageService.clearAuthData();
          } else {
            _isAuthenticated = true;
            await _refreshAccountStatus(notify: false);
            unawaited(_refreshFavouritesFromServer());
          }
        } else {
          await StorageService.clearAuthData();
        }
      }
    } catch (_) {
      _isAuthenticated = false;
    } finally {
      _isBootstrapping = false;
      notifyListeners();
    }
  }

  void _applyStartupState(Map<String, dynamic> state) {
    _hasCompletedStoreSetup = state['hasCompletedStoreSetup'] == true;
    _hasSubscriptionAccess = state['hasSubscriptionAccess'] == true;
    _hasEverSubscribed = state['hasEverSubscribed'] == true;
    _storeName = state['storeName']?.toString() ?? '';
    _storeLogoUrl = state['storeLogoUrl']?.toString() ?? '';
    _storePhone = state['storePhone']?.toString() ?? '';
    final savedNavIndex = state['selectedNavIndex'];
    if (savedNavIndex is num) {
      _selectedNavIndex = savedNavIndex.toInt().clamp(0, 10).toInt();
    }
    _returnToDashboardIfSellSelected();
  }

  Future<void> _refreshAfterWarmStart({
    required bool accessTokenExpired,
  }) async {
    if (accessTokenExpired) {
      try {
        if (!await ApiService.refreshAccessToken()) {
          // Let authenticated API requests confirm whether the refresh token
          // is actually invalid; a temporary server error shouldn't hide cache.
          await _refreshAccountStatus();
          return;
        }
      } catch (_) {
        // Keep the cached workspace visible if the device is temporarily offline.
        return;
      }
    }

    await _refreshAccountStatus();
  }

  Future<void> _persistStartupState() async {
    final userId = await StorageService.getUserId();
    if (userId == null) return;
    await StorageService.saveStartupState(
      userId: userId,
      hasCompletedStoreSetup: _hasCompletedStoreSetup,
      hasSubscriptionAccess: _hasSubscriptionAccess,
      hasEverSubscribed: _hasEverSubscribed,
      storeName: _storeName,
      storeLogoUrl: _storeLogoUrl,
      storePhone: _storePhone,
      selectedNavIndex: _selectedNavIndex,
    );
  }

  Future<void> _refreshAccountStatus({bool notify = true}) async {
    await Future.wait([
      _refreshStoreSetupStatus(persist: false),
      _updateSubscriptionStatus(persist: false, notify: false),
    ]);
    await _persistStartupState();
    if (notify) notifyListeners();
  }

  Future<void> refreshSubscriptionStatus() => _updateSubscriptionStatus();

  Future<void> _updateSubscriptionStatus({
    bool persist = true,
    bool notify = true,
  }) async {
    try {
      final response = await ApiService.get(ApiConfig.subscriptionStatus);
      final data = response is Map ? response['data'] : null;
      final access = data is Map ? data['has_access'] : null;
      if (data is Map) {
        final status = data['status']?.toString().toLowerCase();
        final hasSubscriptionDates = data['starts_utc'] != null ||
            data['ends_utc'] != null ||
            data['grace_ends_utc'] != null;
        final knownSubscriptionStatus = const {
          'active',
          'trialing',
          'grace',
          'expired',
          'canceled',
          'cancelled',
          'past_due',
        }.contains(status);
        if (hasSubscriptionDates ||
            knownSubscriptionStatus ||
            access == true ||
            access == 1) {
          _hasEverSubscribed = true;
        }
      }
      if (access == true || access == 1) {
        _hasSubscriptionAccess = true;
      } else if (access == false || access == 0) {
        _hasSubscriptionAccess = false;
        _returnToDashboardIfSellSelected();
      }
      if (persist) await _persistStartupState();
    } catch (_) {
      // Keep the last known access state when the network is unavailable.
    }
    if (notify) notifyListeners();
  }

  void _returnToDashboardIfSellSelected() {
    if (_hasSubscriptionAccess || _selectedNavIndex != 1) return;
    _selectedNavIndex = 0;
    _navHistory.clear();
  }

  void setNavIndex(int index) {
    if (_selectedNavIndex == index) return;
    _navHistory.add(_selectedNavIndex);
    if (_navHistory.length > 20) _navHistory.removeAt(0);
    _selectedNavIndex = index;
    unawaited(_persistStartupState());
    notifyListeners();
  }

  void goBack() {
    if (_navHistory.isNotEmpty) {
      _selectedNavIndex = _navHistory.removeLast();
    } else if (_selectedNavIndex != 0) {
      _selectedNavIndex = 0;
    } else {
      return;
    }
    unawaited(_persistStartupState());
    notifyListeners();
  }

  Future<void> _refreshStoreSetupStatus({bool persist = true}) async {
    try {
      final response = await ApiService.get(ApiConfig.storeProfile);
      final data = response is Map ? response['data'] : null;
      if (response is Map && response['success'] == true) {
        final profile = data is Map ? data : const <String, dynamic>{};
        final storeName = profile['storeName']?.toString().trim() ?? '';
        _storeName = storeName;
        _storeLogoUrl = profile['logoUrl']?.toString().trim() ?? '';
        final ownerName = profile['ownerName']?.toString().trim() ?? '';
        final email = profile['email']?.toString().trim() ?? '';
        final phone = profile['phone']?.toString().trim() ?? '';
        _storePhone = phone;
        _hasCompletedStoreSetup = storeName.isNotEmpty &&
            ownerName.isNotEmpty &&
            email.isNotEmpty &&
            phone.isNotEmpty;
        if (persist) await _persistStartupState();
      }
    } catch (_) {
      // Keep the last known profile if the device is temporarily offline.
    }
  }

  void completeStoreSetup() {
    if (_hasCompletedStoreSetup) return;
    _hasCompletedStoreSetup = true;
    unawaited(_persistStartupState());
    notifyListeners();
  }

  void updateStoreIdentity({
    required String storeName,
    required String logoUrl,
    String? phone,
  }) {
    _storeName = storeName.trim();
    _storeLogoUrl = logoUrl.trim();
    if (phone != null) _storePhone = phone.trim();
    unawaited(_persistStartupState());
    notifyListeners();
  }

  void setThemeStyle(AppThemeStyle style) {
    if (_themeStyle == style) return;
    _themeStyle = style;
    unawaited(_persistThemePreferences());
    notifyListeners();
  }

  void setPrimaryColor(Color color) {
    if (_primaryColor.toARGB32() == color.toARGB32()) return;
    _primaryColor = color;
    unawaited(_persistThemePreferences());
    notifyListeners();
  }

  void setSecondaryColor(Color color) {
    if (_secondaryColor.toARGB32() == color.toARGB32()) return;
    _secondaryColor = color;
    unawaited(_persistThemePreferences());
    notifyListeners();
  }

  void resetTheme() {
    _themeStyle = AppThemeStyle.light;
    _primaryColor = AppThemePresets.defaultPrimary;
    _secondaryColor = AppThemePresets.defaultSecondary;
    unawaited(_persistThemePreferences());
    notifyListeners();
  }

  Future<void> _persistThemePreferences() =>
      StorageService.saveThemePreferences(
        style: _themeStyle.name,
        primaryColor: _primaryColor.toARGB32(),
        secondaryColor: _secondaryColor.toARGB32(),
      );

  Future<void> completeWelcome() async {
    if (_hasSeenWelcome) return;
    _hasSeenWelcome = true;
    notifyListeners();
    await StorageService.saveHasSeenWelcome();
  }

  Future<bool> login(String username, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final deviceId = await StorageService.getOrCreateDeviceId();
      final response = await ApiService.post(
          ApiConfig.login,
          {
            'username': username,
            'password': password,
            'deviceId': deviceId,
            'deviceName': StorageService.deviceName,
          },
          includeAuthorization: false);

      if (response['success'] == true) {
        final data = response['data'];
        await StorageService.saveAuthData(
          token: data['token'],
          refreshToken: data['refreshToken'],
          username: data['username'],
          userId: data['userId'],
        );
        await _refreshAccountStatus(notify: false);
        _isAuthenticated = true;
        _username = data['username'];
        _favouriteProductIds
          ..clear()
          ..addAll(await StorageService.getFavouriteProductIds());
        _pendingFavouriteOperations
          ..clear()
          ..addAll(await StorageService.getFavouriteSyncOperations());
        _isLoading = false;
        notifyListeners();
        unawaited(_refreshFavouritesFromServer());
        return true;
      } else {
        _errorMessage = response['message'];
      }
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> register(String username, String password) async {
    final usernameError = validateRegistrationUsername(username);
    if (usernameError != null) {
      _errorMessage = usernameError;
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final deviceId = await StorageService.getOrCreateDeviceId();
      final response = await ApiService.post(
          ApiConfig.register,
          {
            'username': username,
            'password': password,
            'deviceId': deviceId,
            'deviceName': StorageService.deviceName,
          },
          includeAuthorization: false);

      if (response['success'] == true) {
        final data = response['data'];
        await StorageService.saveAuthData(
          token: data['token'],
          refreshToken: data['refreshToken'],
          username: data['username'],
          userId: data['userId'],
        );
        await _refreshAccountStatus(notify: false);
        _isAuthenticated = true;
        _username = data['username'];
        _favouriteProductIds
          ..clear()
          ..addAll(await StorageService.getFavouriteProductIds());
        _pendingFavouriteOperations
          ..clear()
          ..addAll(await StorageService.getFavouriteSyncOperations());
        _isLoading = false;
        notifyListeners();
        unawaited(_refreshFavouritesFromServer());
        return true;
      } else {
        _errorMessage = response['message'];
      }
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> requestPasswordReset(String username, String email) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await ApiService.post(
          ApiConfig.forgotPassword,
          {
            'username': username.trim(),
            'email': email.trim(),
          },
          includeAuthorization: false);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> verifyPasswordResetOtp(
      String username, String email, String otp) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final response = await ApiService.post(ApiConfig.verifyPasswordResetOtp,
          {'username': username.trim(), 'email': email.trim(), 'otp': otp},
          includeAuthorization: false);
      final data = response is Map ? response['data'] : null;
      final resetToken = data is Map ? data['resetToken']?.toString() : null;
      if (resetToken == null || resetToken.isEmpty) {
        _errorMessage = 'Unable to verify the code.';
        return null;
      }
      return resetToken;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> resetPassword(String resetToken, String newPassword) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await ApiService.post(
          ApiConfig.resetPassword,
          {
            'resetToken': resetToken,
            'newPassword': newPassword,
          },
          includeAuthorization: false);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  static String? validateRegistrationUsername(String username) {
    final value = username.trim();
    if (value.isEmpty) {
      return 'Username is required.';
    }
    if (value.length < 3 || value.length > 30) {
      return 'Username must be 3 to 30 characters long.';
    }
    if (!_validUsernamePattern.hasMatch(value)) {
      return 'Use only letters, numbers, periods, and underscores. Spaces are not allowed.';
    }
    if (value.startsWith('.') || value.endsWith('.')) {
      return 'Username cannot start or end with a period.';
    }
    if (value.contains('..')) {
      return 'Username cannot contain consecutive periods.';
    }
    return null;
  }

  Future<void> logout({bool revokeRemote = true}) async {
    if (revokeRemote) {
      await ApiService.revokeRefreshToken();
    }
    await StorageService.clearAuthData();
    _isAuthenticated = false;
    _hasSubscriptionAccess = false;
    _hasEverSubscribed = false;
    _hasCompletedStoreSetup = false;
    _username = '';
    _storeName = '';
    _storeLogoUrl = '';
    _storePhone = '';
    _favouriteProductIds.clear();
    _pendingFavouriteOperations.clear();
    _cartItems.clear();
    _selectedNavIndex = 0;
    _navHistory.clear();
    notifyListeners();
  }

  // Cart operations
  void addToCart(Map<String, dynamic> product) {
    final id = product['id'] as int;
    final availableStock = quantityValue(product['stockQuantity']);

    if (_cartItems.containsKey(id)) {
      final currentQty = quantityValue(_cartItems[id]!['quantity']);
      if (currentQty + 1 <= availableStock) {
        _cartItems[id]!['quantity'] = currentQty + 1;
      }
    } else {
      if (availableStock > 0) {
        _cartItems[id] = {
          'product': product,
          'quantity': availableStock < 1 ? availableStock : 1.0,
        };
      }
    }
    notifyListeners();
  }

  void removeFromCart(int productId) {
    if (_cartItems.containsKey(productId)) {
      final currentQty = quantityValue(_cartItems[productId]!['quantity']);
      if (currentQty > 1) {
        _cartItems[productId]!['quantity'] = currentQty - 1;
      } else {
        _cartItems.remove(productId);
      }
    }
    notifyListeners();
  }

  /// Sets an exact quantity so weighed and measured products can be sold in
  /// fractional amounts (for example, 1.5 KG).
  void setCartQuantity(int productId, double quantity) {
    final item = _cartItems[productId];
    if (item == null) return;

    final availableStock = quantityValue(item['product']['stockQuantity']);
    if (quantity <= 0) {
      _cartItems.remove(productId);
    } else if (quantity <= availableStock) {
      item['quantity'] = quantity;
    }
    notifyListeners();
  }

  void clearCart() {
    _cartItems.clear();
    notifyListeners();
  }

  /// Updates instantly on-device, then queues a background API update. This
  /// keeps the control responsive while favourites remain available on another
  /// phone after the sync succeeds.
  void toggleFavourite(int productId) {
    if (_isAuthenticated && !_hasSubscriptionAccess) return;
    final shouldBeFavourite = !_favouriteProductIds.contains(productId);
    if (shouldBeFavourite) {
      _favouriteProductIds.add(productId);
    } else {
      _favouriteProductIds.remove(productId);
    }
    _pendingFavouriteOperations[productId] = shouldBeFavourite;
    notifyListeners();
    unawaited(StorageService.saveFavouriteProductIds(_favouriteProductIds));
    unawaited(StorageService.saveFavouriteSyncOperations(
        _pendingFavouriteOperations));
    unawaited(_syncPendingFavourites());
  }

  Future<void> _refreshFavouritesFromServer() async {
    if (!_isAuthenticated) return;
    try {
      final fromServer = await FavouriteService.fetchIds();
      // Server data is authoritative except for unsent local actions.
      for (final entry in _pendingFavouriteOperations.entries) {
        if (entry.value) {
          fromServer.add(entry.key);
        } else {
          fromServer.remove(entry.key);
        }
      }
      _favouriteProductIds
        ..clear()
        ..addAll(fromServer);
      await StorageService.saveFavouriteProductIds(_favouriteProductIds);
      notifyListeners();
    } catch (_) {
      // The cached list remains available offline; queued updates retry later.
    }
    unawaited(_syncPendingFavourites());
  }

  Future<void> _syncPendingFavourites() async {
    if (_isSyncingFavourites || !_isAuthenticated) return;
    _isSyncingFavourites = true;
    try {
      while (_pendingFavouriteOperations.isNotEmpty) {
        if (!_isAuthenticated) {
          break;
        }
        final operations = Map<int, bool>.from(_pendingFavouriteOperations);
        _pendingFavouriteOperations.clear();
        await StorageService.saveFavouriteSyncOperations(
          _pendingFavouriteOperations,
        );
        for (final entry in operations.entries) {
          try {
            await FavouriteService.setFavourite(
              productId: entry.key,
              isFavourite: entry.value,
            );
          } catch (_) {
            // Preserve the newest local intent if the same item was changed
            // again while this network request was running.
            _pendingFavouriteOperations.putIfAbsent(
              entry.key,
              () => entry.value,
            );
          }
        }
        await StorageService.saveFavouriteSyncOperations(
          _pendingFavouriteOperations,
        );
        // Avoid a tight retry loop while the phone is offline. The persisted
        // operations will be retried on the next app start or user action.
        if (_pendingFavouriteOperations.isNotEmpty) break;
      }
    } finally {
      _isSyncingFavourites = false;
    }
  }
}
