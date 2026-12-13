import 'package:flutter/material.dart';

import '../../../core/state/auth_controller.dart';
import '../../../core/widgets/async_states.dart';
import '../../../data/photo_repository.dart';
import '../../albums/data/album_repository.dart';
import '../../calendar/data/calendar_repository.dart';
import '../../chat/data/chat_repository.dart';
import '../../moments/data/moments_repository.dart';
import '../../planner/data/date_plan_repository.dart';
import '../../timeline/data/timeline_repository.dart';
import '../data/pairing_repository.dart';
import 'couple_home_screen.dart';
import 'pairing_controller.dart';
import 'pairing_screen.dart';

/// Cổng vào sau khi đăng nhập: quyết định người dùng thấy màn Pairing hay
/// Couple Home dựa trên `GET /api/v1/couples/me` (S1-06 + S1-09).
class PairingGate extends StatefulWidget {
  const PairingGate({
    super.key,
    required this.userId,
    required this.auth,
    required this.couples,
    required this.photos,
    required this.timeline,
    this.calendar,
    this.albums,
    this.plans,
    this.moments,
    this.chat,
  });

  final String userId;
  final AuthController auth;
  final CoupleRepository couples;
  final PhotoRepository photos;
  final TimelineRepository timeline;
  final CalendarRepository? calendar;
  final ApiAlbumRepository? albums;
  final ApiDatePlanRepository? plans;
  final ApiMomentsRepository? moments;
  final ApiChatRepository? chat;

  @override
  State<PairingGate> createState() => _PairingGateState();
}

class _PairingGateState extends State<PairingGate> {
  late final PairingController _controller = PairingController(
    repository: widget.couples,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onPairing);
    _controller.load().whenComplete(_onPairing);
  }

  void _onPairing() {
    if (!mounted) return;
    if (_controller.couple == null) {
      _controller.watchPartner();
    } else {
      _controller.stopWatch();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onPairing);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final couple = _controller.couple;
      if (couple == null) {
        if (_controller.isLoading) {
          return const Scaffold(
            body: LoadingStateView(message: 'Đang kiểm tra cặp đôi…'),
          );
        }
        final error = _controller.error;
        if (error != null) {
          return Scaffold(
            body: ErrorStateView(message: error, onRetry: _controller.load),
          );
        }
        return PairingScreen(auth: widget.auth, controller: _controller);
      }
      return CoupleHomeScreen(
        auth: widget.auth,
        controller: _controller,
        userId: widget.userId,
        photos: widget.photos,
        timeline: widget.timeline,
        calendar: widget.calendar,
        albums: widget.albums,
        plans: widget.plans,
        moments: widget.moments,
        chat: widget.chat,
      );
    },
  );
}
