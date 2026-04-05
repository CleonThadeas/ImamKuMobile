import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';

/// Halaman Notifikasi Imam.
class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final _api = ApiService();

  bool _isLoading = true;
  List<dynamic> _notifications = [];
  int _unreadCount = 0;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final response = await _api.get('/notifications');

    if (!mounted) return;

    if (response.success) {
      setState(() {
        _notifications = response.data['notifications'] as List? ?? [];
        _unreadCount = response.data['unread_count'] ?? 0;
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMessage = response.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _markAllRead() async {
    final response = await _api.post('/notifications/read-all');
    if (response.success) {
      _loadNotifications();
    }
  }

  Future<void> _markOneRead(String id) async {
    await _api.post('/notifications/$id/read');
    _loadNotifications();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: AppTheme.accentGold));
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off_rounded,
                size: 48,
                color: AppTheme.textMuted.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            Text(_errorMessage!,
                style: const TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadNotifications,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ]),
        ),
      );
    }

    return Column(
      children: [
        // ── Header with mark-all-read ──
        if (_unreadCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.accentGold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('$_unreadCount belum dibaca',
                      style: const TextStyle(
                          color: AppTheme.accentGold,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                ),
                TextButton.icon(
                  onPressed: _markAllRead,
                  icon: const Icon(Icons.done_all_rounded, size: 16),
                  label: const Text('Tandai Semua',
                      style: TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(
                      foregroundColor: AppTheme.accentGold),
                ),
              ],
            ),
          ),

        // ── List ──
        Expanded(
          child: _notifications.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.notifications_off_rounded,
                        size: 56,
                        color: AppTheme.textMuted.withValues(alpha: 0.4)),
                    const SizedBox(height: 12),
                    const Text('Belum ada notifikasi',
                        style: TextStyle(color: AppTheme.textMuted)),
                  ]),
                )
              : RefreshIndicator(
                  onRefresh: _loadNotifications,
                  color: AppTheme.accentGold,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _notifications.length,
                    itemBuilder: (context, index) =>
                        _buildNotificationItem(_notifications[index]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildNotificationItem(dynamic notif) {
    final data = notif is Map<String, dynamic> ? notif : {};
    final type = data['type'] ?? '';
    final notifData = data['data'] ?? {};
    final isRead = data['is_read'] == true;
    final createdAt = data['created_at'] ?? '';
    final id = data['id'] ?? '';

    // Determine icon and message based on notification type
    IconData icon = Icons.notifications_rounded;
    Color color = AppTheme.accentBlue;
    String title = 'Notifikasi';
    String body = '';

    if (type.contains('SwapRequested')) {
      icon = Icons.swap_horiz_rounded;
      color = AppTheme.accentGold;
      title = 'Permintaan Swap';
      body = notifData['message'] ?? 'Ada permintaan swap baru.';
    } else if (type.contains('SwapAccepted')) {
      icon = Icons.handshake_rounded;
      color = AppTheme.accentGreen;
      title = 'Swap Diterima';
      body = notifData['message'] ?? 'Swap jadwal telah diterima.';
    } else if (type.contains('ScheduleReminder')) {
      icon = Icons.alarm_rounded;
      color = AppTheme.accentBlue;
      title = 'Pengingat Jadwal';
      body = notifData['message'] ?? 'Anda memiliki jadwal yang akan datang.';
    } else if (type.contains('Broadcast')) {
      icon = Icons.campaign_rounded;
      color = AppTheme.accentGold;
      title = 'Pengumuman';
      body = notifData['message'] ?? notifData['body'] ?? '';
    } else {
      body = notifData['message'] ?? notifData.toString();
    }

    // Parse time
    String timeAgo = '';
    if (createdAt.isNotEmpty) {
      try {
        final dt = DateTime.parse(createdAt);
        final diff = DateTime.now().difference(dt);
        if (diff.inMinutes < 60) {
          timeAgo = '${diff.inMinutes}m lalu';
        } else if (diff.inHours < 24) {
          timeAgo = '${diff.inHours}j lalu';
        } else {
          timeAgo = '${diff.inDays}h lalu';
        }
      } catch (_) {}
    }

    return GestureDetector(
      onTap: () {
        if (!isRead) _markOneRead(id.toString());
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isRead
              ? AppTheme.cardColor
              : AppTheme.cardColor.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isRead
                ? AppTheme.dividerColor.withValues(alpha: 0.3)
                : color.withValues(alpha: 0.3),
          ),
        ),
        child: Row(children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(title,
                        style: TextStyle(
                          fontWeight: isRead ? FontWeight.w500 : FontWeight.w600,
                          fontSize: 14,
                          color: AppTheme.textPrimary,
                        )),
                  ),
                  if (!isRead)
                    Container(
                      width: 8, height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                ]),
                const SizedBox(height: 3),
                Text(body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.textSecondary)),
                if (timeAgo.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(timeAgo,
                      style: const TextStyle(
                          fontSize: 11, color: AppTheme.textMuted)),
                ],
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
