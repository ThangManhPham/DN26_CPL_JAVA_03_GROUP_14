import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as im;
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/state/auth_controller.dart';
import '../../../core/theme/app_theme.dart';
import 'validators.dart';

/// Màn hồ sơ cá nhân: ảnh đại diện, tên hiển thị, đăng xuất.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.auth});

  final AuthController auth;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final String _originalName;
  bool _busy = false;
  String? _error;
  Uint8List? _avatar;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.auth.user?.displayName ?? '');
    _originalName = _name.text;
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await widget.auth.refreshProfile();
      if (!mounted) return;
      final latest = widget.auth.user?.displayName;
      if (latest != null && _name.text == _originalName) _name.text = latest;
      await _loadAvatar();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không thể tải hồ sơ mới nhất.');
    }
  }

  Future<void> _loadAvatar() async {
    final user = widget.auth.user;
    if (user == null || !user.hasAvatar) {
      if (mounted) setState(() => _avatar = null);
      return;
    }
    final bytes = await widget.auth.avatarOf(user.id);
    if (mounted) setState(() => _avatar = bytes);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.updateDisplayName(_name.text.trim());
      if (mounted) Navigator.of(context).maybePop();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Không thể lưu hồ sơ. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    await widget.auth.logout();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _chooseAvatar() async {
    if (_busy) return;
    final choice = await showModalBottomSheet<_AvatarChoice>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('avatarGallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn từ thư viện'),
              onTap: () => Navigator.of(sheetContext).pop(_AvatarChoice.gallery),
            ),
            ListTile(
              key: const Key('avatarCamera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Chụp ảnh'),
              onTap: () => Navigator.of(sheetContext).pop(_AvatarChoice.camera),
            ),
            if (_avatar != null || widget.auth.user?.hasAvatar == true)
              ListTile(
                key: const Key('avatarClear'),
                leading: const Icon(Icons.hide_image_outlined),
                title: const Text('Gỡ ảnh đại diện'),
                onTap: () => Navigator.of(sheetContext).pop(_AvatarChoice.clear),
              ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == _AvatarChoice.clear) {
      final cleared = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Gỡ ảnh đại diện?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Giữ ảnh'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Gỡ'),
            ),
          ],
        ),
      );
      if (cleared == true) await _clearAvatar();
      return;
    }
    final picked = await ImagePicker().pickImage(
      source: choice == _AvatarChoice.camera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;
    await _upload(await picked.readAsBytes());
  }

  Future<void> _upload(Uint8List raw) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final prepared = await _asAvatar(raw);
      await widget.auth.uploadAvatar(prepared.$1, prepared.$2);
      if (mounted) setState(() => _avatar = prepared.$1);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không đặt được ảnh đại diện. Thử JPEG hoặc PNG.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearAvatar() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.clearAvatar();
      if (mounted) setState(() => _avatar = null);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không gỡ được ảnh đại diện.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.user;
    final initial = user == null || user.displayName.isEmpty
        ? '?'
        : user.displayName.characters.first.toUpperCase();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hồ sơ của tôi'),
        leading: IconButton(
          tooltip: 'Quay lại',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        child: user == null
            ? const SizedBox.shrink()
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      Center(
                        child: Semantics(
                          button: true,
                          label: 'Đặt ảnh đại diện',
                          child: InkWell(
                            key: const Key('avatarButton'),
                            customBorder: const CircleBorder(),
                            onTap: _busy ? null : _chooseAvatar,
                            child: CircleAvatar(
                              radius: 52,
                              backgroundColor: AppColors.softRose,
                              backgroundImage: _avatar == null ? null : MemoryImage(_avatar!),
                              child: _avatar == null
                                  ? Text(
                                      initial,
                                      style: Theme.of(context).textTheme.headlineMedium
                                          ?.copyWith(color: AppColors.rose),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        key: const Key('changeAvatar'),
                        onPressed: _busy ? null : _chooseAvatar,
                        child: const Text('Đặt ảnh đại diện'),
                      ),
                      const Text(
                        'Ảnh chỉ bạn và người ấy xem được. JPEG hoặc PNG, tối đa 10 MB.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'Thông tin cá nhân',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Tên này sẽ hiển thị trong không gian chung của hai bạn.',
                      ),
                      const SizedBox(height: 28),
                      Form(
                        key: _form,
                        child: TextFormField(
                          key: const Key('profileNameField'),
                          controller: _name,
                          enabled: !_busy,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Tên hiển thị',
                          ),
                          validator: validateDisplayName,
                        ),
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        initialValue: user.email,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          helperText: 'Email hiện chưa thể thay đổi',
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 18),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            key: const Key('profileError'),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      FilledButton(
                        key: const Key('saveProfile'),
                        onPressed: _busy ? null : _save,
                        child: _busy
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Lưu thay đổi'),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        key: const Key('logoutButton'),
                        onPressed: _busy ? null : _logout,
                        child: const Text('Đăng xuất'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

enum _AvatarChoice { gallery, camera, clear }

String? _imageKind(Uint8List bytes) {
  if (bytes.length >= 3 && bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 137 &&
      bytes[1] == 80 &&
      bytes[2] == 78 &&
      bytes[3] == 71) {
    return 'image/png';
  }
  return null;
}

Future<(Uint8List, String)> _asAvatar(Uint8List bytes) async {
  final kind = _imageKind(bytes);
  if (kind != null && bytes.length <= 10 * 1024 * 1024) {
    return (bytes, kind);
  }
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: 800);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final width = image.width;
  final height = image.height;
  image.dispose();
  if (raw == null) throw StateError('empty image');
  final pixels = raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes);
  final decoded = im.Image.fromBytes(
    width: width,
    height: height,
    bytes: pixels.buffer,
    numChannels: 4,
    order: im.ChannelOrder.rgba,
  );
  final jpeg = Uint8List.fromList(im.encodeJpg(decoded, quality: 85));
  if (jpeg.length > 10 * 1024 * 1024) throw StateError('too large');
  return (jpeg, 'image/jpeg');
}
