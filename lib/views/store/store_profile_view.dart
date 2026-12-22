import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../config/api_config.dart';
import '../../providers/app_provider.dart';
import '../../services/adaptive_image_service.dart';
import '../../services/api_service.dart';
import '../../services/platform_capabilities.dart';
import '../../widgets/adaptive_image_preview.dart';
import '../../widgets/workspace_ui.dart';

class StoreProfileView extends StatefulWidget {
  const StoreProfileView({
    super.key,
    this.setupRequired = false,
  });

  final bool setupRequired;

  @override
  State<StoreProfileView> createState() => _StoreProfileViewState();
}

class _StoreProfileViewState extends State<StoreProfileView> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingLogo = false;
  bool _showEditor = false;

  final _storeNameController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _districtController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _gstController = TextEditingController();

  String _logoUrl = '';
  XFile? _pickedLogoFile;

  @override
  void initState() {
    super.initState();
    _showEditor = widget.setupRequired;
    _loadProfile();
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _ownerNameController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _pincodeController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _gstController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.getCached(
        ApiConfig.storeProfile,
        ttl: const Duration(minutes: 10),
        forceRefresh: forceRefresh,
      );
      if (res['success'] == true && res['data'] != null) {
        final data = res['data'];
        _storeNameController.text = data['storeName'] ?? '';
        _ownerNameController.text = data['ownerName'] ?? '';
        _addressController.text = data['address'] ?? '';
        _cityController.text = data['city'] ?? '';
        _districtController.text = data['district'] ?? '';
        _pincodeController.text = data['pincode'] ?? '';
        _emailController.text = data['email'] ?? '';
        _phoneController.text = data['phone'] ?? '';
        _gstController.text = data['gstNumber'] ?? '';
        _logoUrl = data['logoUrl'] ?? '';
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _pickLogo() async {
    try {
      final image = await AdaptiveImageService.pickForUser(
        context,
        sheetTitle: 'Store logo',
        galleryLabel: 'Choose logo image',
      );
      if (image == null) return;

      setState(() {
        _pickedLogoFile = image;
        _isUploadingLogo = true;
      });

      final url = await ApiService.uploadImage(image);
      if (url != null && mounted) {
        setState(() {
          _logoUrl = url;
          _isUploadingLogo = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingLogo = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Logo upload failed: ${e.toString().replaceAll("Exception: ", "")}',
            ),
          ),
        );
      }
    }
  }

  Future<void> _saveProfile() async {
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final validEmail = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);
    final validPhone = RegExp(r'^[0-9+()\-\s]{7,20}$').hasMatch(phone);
    if (_storeNameController.text.trim().isEmpty ||
        _ownerNameController.text.trim().isEmpty ||
        (widget.setupRequired && (email.isEmpty || phone.isEmpty))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.setupRequired
              ? 'Store name, owner name, email, and phone are required.'
              : 'Store name and owner name are required.'),
        ),
      );
      return;
    }
    if (widget.setupRequired && (!validEmail || !validPhone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter a valid email address and phone number.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final res = await ApiService.post(ApiConfig.storeProfile, {
        'storeName': _storeNameController.text.trim(),
        'ownerName': _ownerNameController.text.trim(),
        'address': _addressController.text.trim(),
        'city': _cityController.text.trim(),
        'district': _districtController.text.trim(),
        'pincode': _pincodeController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'gstNumber': _gstController.text.trim(),
        'existingLogoUrl': _logoUrl,
      });

      if (res['success'] == true && mounted) {
        context.read<AppProvider>().updateStoreIdentity(
              storeName: _storeNameController.text,
              logoUrl: _logoUrl,
            );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.setupRequired
                ? 'Store registration complete.'
                : 'Store profile saved successfully.'),
          ),
        );
        setState(() => _showEditor = false);
        if (widget.setupRequired) {
          context.read<AppProvider>().completeStoreSetup();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Error: ${e.toString().replaceAll("Exception: ", "")}'),
          ),
        );
      }
    }
    if (mounted) setState(() => _isSaving = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (widget.setupRequired) {
      return Scaffold(
        body: WorkspaceBackdrop(
          child: WorkspacePage(child: _buildEditor()),
        ),
      );
    }

    return WorkspacePage(
      child: _showEditor ? _buildEditor() : _buildProfile(),
    );
  }

  Widget _buildProfile() {
    final location = [
      _addressController.text,
      _cityController.text,
      _districtController.text,
      _pincodeController.text,
    ].where((part) => part.trim().isNotEmpty).join(', ');

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        PageIntro(
          eyebrow: 'Business',
          title: 'Business profile',
          description: 'Your store, contact, and registration details in one place.',
          action: IconButton(
            onPressed: _isLoading ? null : () => _loadProfile(forceRefresh: true),
            tooltip: 'Refresh store profile',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
        const SizedBox(height: 16),
        _BusinessProfileHero(
          storeName: _storeNameController.text,
          ownerName: _ownerNameController.text,
          username: context.read<AppProvider>().username,
          logoUrl: _logoUrl,
          pickedLogoFile: _pickedLogoFile,
          onEdit: () => setState(() => _showEditor = true),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 720;
            final contact = _ProfileSection(
              title: 'Contact details',
              icon: Icons.contact_phone_outlined,
              children: [
                _ProfileInfoRow(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: _phoneController.text.isEmpty
                      ? 'Not added'
                      : _phoneController.text,
                ),
                _ProfileInfoRow(
                  icon: Icons.mail_outline_rounded,
                  label: 'Email',
                  value: _emailController.text.isEmpty
                      ? 'Not added'
                      : _emailController.text,
                ),
              ],
            );
            final business = _ProfileSection(
              title: 'Business details',
              icon: Icons.business_outlined,
              children: [
                _ProfileInfoRow(
                  icon: Icons.location_on_outlined,
                  label: 'Business address',
                  value: location.isEmpty ? 'Not added' : location,
                ),
                _ProfileInfoRow(
                  icon: Icons.verified_outlined,
                  label: 'GSTIN',
                  value: _gstController.text.isEmpty
                      ? 'Not added'
                      : _gstController.text,
                ),
              ],
            );
            if (compact) {
              return Column(children: [contact, const SizedBox(height: 16), business]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: contact),
                const SizedBox(width: 16),
                Expanded(child: business),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildEditor() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        PageIntro(
          eyebrow: widget.setupRequired ? 'Welcome' : 'Business',
          title:
              widget.setupRequired ? 'Set up your store' : 'Edit store profile',
          description: widget.setupRequired
              ? 'Add your store name and owner details to unlock your workspace.'
              : 'Update your business details.',
          action: widget.setupRequired
              ? null
              : OutlinedButton.icon(
                  onPressed: () => setState(() => _showEditor = false),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Back'),
                ),
        ),
        const SizedBox(height: 16),
        SectionPanel(
          title: 'Business details',
          subtitle: 'Keep your store details up to date.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: GestureDetector(
                  onTap: _pickLogo,
                  child: Stack(
                    children: [
                      _LogoBadge(
                        logoUrl: _logoUrl,
                        pickedLogoFile: _pickedLogoFile,
                        large: true,
                        loading: _isUploadingLogo,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            PlatformCapabilities.supportsCameraCapture
                                ? Icons.camera_alt_rounded
                                : Icons.upload_file_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _FormPair(
                first: _textField('Store name *', _storeNameController),
                second: _textField('Owner name *', _ownerNameController),
              ),
              const SizedBox(height: 12),
              _FormPair(
                first: _textField('GSTIN number', _gstController),
                second: _textField(
                  widget.setupRequired ? 'Phone number *' : 'Phone number',
                  _phoneController,
                  keyboardType: TextInputType.phone,
                ),
              ),
              const SizedBox(height: 12),
              _textField(
                widget.setupRequired ? 'Email address *' : 'Email address',
                _emailController,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              _textField('Address', _addressController, maxLines: 2),
              const SizedBox(height: 12),
              _FormPair(
                first: _textField('City', _cityController),
                second: _textField('District', _districtController),
              ),
              const SizedBox(height: 12),
              _textField('Pincode', _pincodeController),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed:
                      (_isSaving || _isUploadingLogo) ? null : _saveProfile,
                  child: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save store profile'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _textField(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label),
    );
  }
}

class _LogoBadge extends StatelessWidget {
  const _LogoBadge({
    required this.logoUrl,
    required this.pickedLogoFile,
    this.large = false,
    this.loading = false,
  });

  final String logoUrl;
  final XFile? pickedLogoFile;
  final bool large;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final size = large ? 110.0 : 82.0;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .24),
        shape: BoxShape.circle,
      ),
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : AdaptiveImagePreview(
              pickedImage: pickedLogoFile,
              imageUrl: logoUrl,
              fit: BoxFit.cover,
              width: size,
              height: size,
              placeholder: Center(
                child: Icon(
                  Icons.storefront_rounded,
                  color: scheme.primary,
                  size: size / 2.4,
                ),
              ),
            ),
    );
  }
}

class _BusinessProfileHero extends StatelessWidget {
  const _BusinessProfileHero({
    required this.storeName,
    required this.ownerName,
    required this.username,
    required this.logoUrl,
    required this.pickedLogoFile,
    required this.onEdit,
  });

  final String storeName;
  final String ownerName;
  final String username;
  final String logoUrl;
  final XFile? pickedLogoFile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            scheme.primary.withValues(alpha: .14),
            scheme.secondary.withValues(alpha: .08),
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: scheme.primary.withValues(alpha: .16)),
      ),
      child: Column(
        children: [
          _LogoBadge(
            logoUrl: logoUrl,
            pickedLogoFile: pickedLogoFile,
            large: true,
          ),
          const SizedBox(height: 14),
          Text(
            storeName.trim().isEmpty ? 'Your business' : storeName.trim(),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            ownerName.trim().isEmpty
                ? 'Business owner details not added'
                : 'Owned by ${ownerName.trim()}',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface.withValues(alpha: .68),
                ),
          ),
          if (username.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: .62),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '@${username.trim()}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit profile'),
          ),
        ],
      ),
    );
  }
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SurfacePanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: scheme.primary),
              ),
              const SizedBox(width: 10),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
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
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: scheme.onSurface.withValues(alpha: .55)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.onSurface.withValues(alpha: .58),
                )),
                const SizedBox(height: 3),
                Text(value, style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormPair extends StatelessWidget {
  const _FormPair({
    required this.first,
    required this.second,
  });

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 760;
    if (narrow) {
      return Column(
        children: [
          first,
          const SizedBox(height: 12),
          second,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: first),
        const SizedBox(width: 12),
        Expanded(child: second),
      ],
    );
  }
}
