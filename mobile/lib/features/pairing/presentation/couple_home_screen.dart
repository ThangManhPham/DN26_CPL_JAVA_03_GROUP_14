import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/state/auth_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/photo_repository.dart';
import '../../albums/data/album_repository.dart';
import '../../albums/presentation/albums_screen.dart';
import '../../auth/presentation/profile_screen.dart';
import '../../calendar/data/calendar_repository.dart';
import '../../calendar/presentation/couple_calendar_screen.dart';
import '../../chat/data/chat_repository.dart';
import '../../chat/presentation/chat_screen.dart';
import '../../moments/data/moments_repository.dart';
import '../../moments/presentation/moments_screen.dart';
import '../../planner/data/date_plan_repository.dart';
import '../../planner/presentation/couple_map_screen.dart';
import '../../planner/presentation/date_plans_screen.dart';
import '../../timeline/data/timeline_repository.dart';
import '../data/pairing_models.dart';
import 'locket_camera.dart';
import 'pairing_controller.dart';

/// Couple Home: thông tin cặp đôi và lối vào ảnh, timeline, lịch, album, kế hoạch.
/// Hủy ghép đôi chỉ tách tài khoản. Ảnh, album, lịch và kế hoạch được giữ.
class CoupleHomeScreen extends StatefulWidget {
  const CoupleHomeScreen({
    super.key,
    required this.auth,
    required this.controller,
    required this.userId,
    required this.photos,
    required this.timeline,
    this.calendar,
    this.albums,
    this.plans,
    this.moments,
    this.chat,
  });

  final AuthController auth;
  final PairingController controller;
  final String userId;
  final PhotoRepository photos;
  final TimelineRepository timeline;
  final CalendarRepository? calendar;
  final ApiAlbumRepository? albums;
  final ApiDatePlanRepository? plans;
  final ApiMomentsRepository? moments;
  final ApiChatRepository? chat;

  @override
  State<CoupleHomeScreen> createState() => _CoupleHomeScreenState();
}

class _CoupleHomeScreenState extends State<CoupleHomeScreen> {
  final _scaffold = GlobalKey<ScaffoldState>();
  bool _busy = false;
  String? _actionError;
  int _avatarRevision = 0;
  int _onThisDayCount = 0;
  int _lettersToday = 0;

  @override
  void initState() {
    super.initState();
    _loadMomentsTeaser();
  }

  Future<void> _loadMomentsTeaser() async {
    final moments = widget.moments;
    if (moments == null) return;
    try {
      final photos = await moments.onThisDay();
      final notes = await moments.sealedMessages();
      if (!mounted) return;
      setState(() {
        _onThisDayCount = photos.length;
        _lettersToday = notes
            .where((note) => !note.sealed && calendarDaysUntil(note.openOn) == 0)
            .length;
      });
    } catch (_) {}
  }

  Future<void> _openMoments() async {
    final moments = widget.moments;
    if (moments == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MomentsScreen(
          moments: moments,
          timeline: widget.timeline,
          userId: widget.userId,
          initialTab: _lettersToday > 0 && _onThisDayCount == 0 ? 1 : 0,
        ),
      ),
    );
    if (mounted) await _loadMomentsTeaser();
  }

  Future<void> _confirmUnpair() async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Hủy ghép đôi?'),
            content: const Text(
              'Hai tài khoản sẽ tách ra. Ảnh, album, lịch và kế hoạch không bị xóa. '
              'Sau khi tách, hai bạn không còn xem được nội dung chung trong app.',
            ),
            actions: [
              TextButton(
                key: const Key('unpairCancel'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Ở lại'),
              ),
              FilledButton(
                key: const Key('unpairConfirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Tách tài khoản'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      await widget.controller.unpair();
    } on ApiException catch (error) {
      if (mounted) setState(() => _actionError = error.userMessage);
    } catch (_) {
      if (mounted) {
        setState(() => _actionError = 'Không thể hủy ghép đôi. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final couple = widget.controller.couple;
    final user = widget.auth.user;
    if (couple == null || user == null) return const SizedBox.shrink();
    final partner = couple.partnerOf(widget.userId);
    return Scaffold(
      key: _scaffold,
      drawerEnableOpenDragGesture: false,
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.softRose,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.favorite,
                        size: 36,
                        color: AppColors.rose,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Bạn và ${partner?.displayName ?? 'người ấy'}',
                        key: const Key('coupleTitle'),
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 10),
                      Text('Trạng thái: ${_statusLabel(couple.status)}'),
                      const SizedBox(height: 6),
                      Text(
                        'Ngày kỷ niệm: '
                        '${couple.anniversaryDate == null ? 'chưa đặt' : formatLocalDateTime(couple.anniversaryDate!)}',
                        key: const Key('coupleAnniversary'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'Thành viên',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final member in couple.members)
                  ListTile(
                    key: Key('member_${member.id}'),
                    contentPadding: EdgeInsets.zero,
                    leading: _MemberAvatar(
                      key: ValueKey('avatar_${member.id}_$_avatarRevision'),
                      auth: widget.auth,
                      member: member,
                    ),
                    title: Text(
                      member.id == widget.userId
                          ? '${member.displayName} (bạn)'
                          : member.displayName,
                    ),
                    subtitle: Text(_roleLabel(member.role)),
                  ),
                const SizedBox(height: 12),
                ListTile(
                  key: const Key('openProfile'),
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Hồ sơ'),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ProfileScreen(auth: widget.auth),
                      ),
                    );
                    if (!mounted) return;
                    await widget.controller.load();
                    if (mounted) setState(() => _avatarRevision++);
                  },
                ),
                ListTile(
                  key: const Key('openChat'),
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: const Text('Phòng chat của hai bạn'),
                  enabled: widget.chat != null,
                  subtitle: widget.chat == null
                      ? const Text('Chưa có trong dữ liệu mẫu.')
                      : null,
                  onTap: widget.chat == null
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ChatScreen(
                              chat: widget.chat!,
                              userId: widget.userId,
                              partnerName: partner?.displayName ?? 'Người ấy',
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('openCalendar'),
                  onPressed: widget.calendar == null
                      ? null
                      : () async {
                          await Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => CoupleCalendarScreen(
                                repository: widget.calendar!,
                                timeline: widget.timeline,
                                token: widget.auth.token ?? '',
                                onBack: () => Navigator.of(context).pop(),
                                onLogout: widget.auth.forceLogout,
                              ),
                            ),
                          );
                          if (mounted && widget.auth.isAuthenticated) {
                            await widget.controller.load();
                          }
                        },
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: const Text('Ngày kỷ niệm & lịch chung'),
                ),
                if (widget.calendar == null)
                  const Text(
                    'Lịch chung chưa khả dụng trong chế độ dữ liệu mẫu.',
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('openAlbums'),
                  onPressed: widget.albums == null
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AlbumsScreen(
                              albums: widget.albums!,
                              timeline: widget.timeline,
                            ),
                          ),
                        ),
                  icon: const Icon(Icons.photo_album_outlined),
                  label: const Text('Album chung'),
                ),
                if (widget.albums == null)
                  const Text('Album chưa khả dụng trong chế độ dữ liệu mẫu.'),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('openPlans'),
                  onPressed: widget.plans == null
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DatePlansScreen(plans: widget.plans!),
                          ),
                        ),
                  icon: const Icon(Icons.event_note_outlined),
                  label: const Text('Kế hoạch hẹn'),
                ),
                if (widget.plans == null)
                  const Text('Kế hoạch hẹn chưa khả dụng trong chế độ dữ liệu mẫu.'),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('openCoupleMap'),
                  onPressed: widget.plans == null
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CoupleMapScreen(plans: widget.plans!),
                          ),
                        ),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Bản đồ kỷ niệm'),
                ),
                if (widget.plans == null)
                  const Text('Bản đồ kỷ niệm chưa khả dụng trong chế độ dữ liệu mẫu.'),
                const SizedBox(height: 12),
                if (_onThisDayCount > 0 || _lettersToday > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: AppColors.softRose,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        key: const Key('momentsTeaser'),
                        borderRadius: BorderRadius.circular(16),
                        onTap: widget.moments == null ? null : _openMoments,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          child: Row(
                            children: [
                              const Icon(Icons.auto_awesome, color: AppColors.rose),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _teaserText(),
                                  style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                OutlinedButton.icon(
                  key: const Key('openMoments'),
                  onPressed: widget.moments == null ? null : _openMoments,
                  icon: const Icon(Icons.favorite_outline),
                  label: const Text('Kỷ niệm'),
                ),
                if (widget.moments == null)
                  const Text('Kỷ niệm chưa khả dụng trong chế độ dữ liệu mẫu.'),
                if (_actionError != null) ...[
                  const SizedBox(height: 18),
                  Text(
                    _actionError!,
                    key: const Key('coupleHomeError'),
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const SizedBox(height: 32),
                TextButton(
                  key: const Key('unpairButton'),
                  onPressed: _busy ? null : _confirmUnpair,
                  child: _busy
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Hủy ghép đôi'),
                ),
                TextButton(
                  key: const Key('coupleLogout'),
                  onPressed: _busy ? null : widget.auth.logout,
                  child: const Text('Đăng xuất'),
                ),
              ],
            ),
        ),
      ),
      body: LocketCamera(
        key: const Key('locketCamera'),
        photos: widget.photos,
        timeline: widget.timeline,
        token: widget.auth.token ?? '',
        userId: widget.userId,
        partnerName: partner?.displayName ?? 'người ấy',
        onOpenMenu: () => _scaffold.currentState?.openDrawer(),
        chat: widget.chat,
        onOpenChat: widget.chat == null
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ChatScreen(
                    chat: widget.chat!,
                    userId: widget.userId,
                    partnerName: partner?.displayName ?? 'Người ấy',
                  ),
                ),
              ),
      ),
    );
  }

  String _teaserText() {
    if (_onThisDayCount > 0 && _lettersToday > 0) {
      return 'Hôm nay có $_onThisDayCount kỷ niệm năm xưa và phong thư vừa mở.';
    }
    if (_lettersToday > 0) {
      return 'Có phong thư vừa mở. Bấm để đọc.';
    }
    if (_onThisDayCount == 1) {
      return 'Hôm nay năm xưa có 1 ảnh. Xem lại nhé.';
    }
    return 'Hôm nay năm xưa có $_onThisDayCount ảnh. Xem lại nhé.';
  }

  static String _statusLabel(String status) =>
      status == 'ACTIVE' ? 'Đang hoạt động' : status;

  static String _roleLabel(String role) =>
      role == 'OWNER' ? 'Người tạo cặp đôi' : 'Thành viên';
}

class _MemberAvatar extends StatefulWidget {
  const _MemberAvatar({super.key, required this.auth, required this.member});

  final AuthController auth;
  final CoupleMember member;

  @override
  State<_MemberAvatar> createState() => _MemberAvatarState();
}

class _MemberAvatarState extends State<_MemberAvatar> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!widget.member.hasAvatar) return;
    final bytes = await widget.auth.avatarOf(widget.member.id);
    if (mounted && bytes != null) setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.member.displayName.isEmpty
        ? '?'
        : widget.member.displayName.characters.first.toUpperCase();
    return CircleAvatar(
      backgroundColor: AppColors.softRose,
      backgroundImage: _bytes == null ? null : MemoryImage(_bytes!),
      child: _bytes == null
          ? Text(initial, style: const TextStyle(color: AppColors.rose))
          : null,
    );
  }
}
