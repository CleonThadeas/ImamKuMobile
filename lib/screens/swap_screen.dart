import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';

/// Halaman Swap Jadwal — lihat swap tersedia & riwayat swap saya.
class SwapScreen extends StatefulWidget {
  const SwapScreen({super.key});

  @override
  State<SwapScreen> createState() => _SwapScreenState();
}

class _SwapScreenState extends State<SwapScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  late TabController _tabController;

  bool _isLoading = true;
  List<dynamic> _availableSwaps = [];
  List<dynamic> _mySwaps = [];
  List<dynamic> _mySwappableSchedules = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadSwaps();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadSwaps() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final response = await _api.get('/swaps');

    if (!mounted) return;

    if (response.success) {
      setState(() {
        _availableSwaps = response.data['available_swaps'] as List? ?? [];
        _mySwaps = response.data['my_swaps'] as List? ?? [];
        _mySwappableSchedules =
            response.data['my_swappable_schedules'] as List? ?? [];
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMessage = response.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _requestSwap(int scheduleId) async {
    final response =
        await _api.post('/swaps', body: {'schedule_id': scheduleId});

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(response.message),
      backgroundColor:
          response.success ? AppTheme.accentGreen : AppTheme.accentRed,
    ));

    if (response.success) _loadSwaps();
  }

  Future<void> _respondSwap(int swapId, String action,
      {int? targetScheduleId}) async {
    final body = <String, dynamic>{'action': action};
    if (targetScheduleId != null) {
      body['target_schedule_id'] = targetScheduleId;
    }

    final response = await _api.post('/swaps/$swapId/respond', body: body);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(response.message),
      backgroundColor:
          response.success ? AppTheme.accentGreen : AppTheme.accentRed,
    ));

    if (response.success) _loadSwaps();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Tabs ──
        Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TabBar(
            controller: _tabController,
            indicator: BoxDecoration(
              color: AppTheme.accentGold,
              borderRadius: BorderRadius.circular(10),
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            labelColor: AppTheme.primaryDark,
            unselectedLabelColor: AppTheme.textMuted,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            dividerColor: Colors.transparent,
            tabs: [
              Tab(
                  text:
                      'Tersedia (${_isLoading ? '-' : _availableSwaps.length})'),
              Tab(text: 'Riwayat Saya (${_isLoading ? '-' : _mySwaps.length})'),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // ── Broadcast Swap Button ──
        if (_mySwappableSchedules.isNotEmpty && !_isLoading) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showCreateSwapDialog(),
                icon: const Icon(Icons.campaign_rounded, size: 18),
                label: const Text('Broadcast Swap Jadwal'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.accentGold,
                  side: BorderSide(
                      color: AppTheme.accentGold.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],

        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildSwapList(_availableSwaps, isAvailable: true),
              _buildSwapList(_mySwaps, isAvailable: false),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSwapList(List<dynamic> swaps, {required bool isAvailable}) {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: AppTheme.accentGold));
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_rounded,
              size: 48, color: AppTheme.textMuted),
          const SizedBox(height: 12),
          Text(_errorMessage!,
              style: const TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadSwaps,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba Lagi'),
          ),
        ]),
      );
    }

    if (swaps.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.swap_horiz_rounded,
              size: 48, color: AppTheme.textMuted.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          Text(
              isAvailable ? 'Tidak ada swap tersedia' : 'Belum ada riwayat swap',
              style: const TextStyle(color: AppTheme.textMuted)),
        ]),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadSwaps,
      color: AppTheme.accentGold,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: swaps.length,
        itemBuilder: (context, index) =>
            _buildSwapCard(swaps[index], isAvailable: isAvailable),
      ),
    );
  }

  Widget _buildSwapCard(dynamic swap, {required bool isAvailable}) {
    final data = swap is Map<String, dynamic> ? swap : {};
    final schedule = data['schedule'] ?? {};
    final requester = data['requester'] ?? {};
    final status = data['status'] ?? 'pending';
    final date = schedule['date'] ?? '-';
    final prayerType = schedule['prayer_type'] ?? '-';
    final requesterName = requester['name'] ?? '-';

    Color statusColor = AppTheme.accentGold;
    if (status == 'accepted') statusColor = AppTheme.accentGreen;
    if (status == 'rejected' || status == 'expired') {
      statusColor = AppTheme.accentRed;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.swap_horiz_rounded,
                  color: statusColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$prayerType — $date',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: AppTheme.textPrimary)),
                  const SizedBox(height: 2),
                  Text('Oleh: $requesterName',
                      style: const TextStyle(
                          fontSize: 12, color: AppTheme.textSecondary)),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(status.toUpperCase(),
                  style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ),
          ]),
          if (isAvailable &&
              status == 'pending' &&
              _mySwappableSchedules.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showAcceptDialog(data['id']),
                icon: const Icon(Icons.handshake_rounded, size: 18),
                label: const Text('Terima Swap'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
          if (!isAvailable && status == 'pending') ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _respondSwap(data['id'], 'cancel'),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Batalkan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.accentRed,
                  side: const BorderSide(color: AppTheme.accentRed),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showCreateSwapDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pilih Jadwal untuk Di-swap',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: AppTheme.textPrimary)),
            const SizedBox(height: 4),
            const Text('Jadwal akan disiarkan ke semua imam lain.',
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
            const SizedBox(height: 16),
            ..._mySwappableSchedules.map((s) {
              final data = s is Map<String, dynamic> ? s : {};
              final pt = data['prayer_type']?['name'] ?? '-';
              final d = data['date_formatted'] ?? data['date'] ?? '-';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40, height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.accentBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.calendar_today_rounded,
                      color: AppTheme.accentBlue, size: 18),
                ),
                title: Text(pt,
                    style: const TextStyle(color: AppTheme.textPrimary)),
                subtitle: Text(d,
                    style: const TextStyle(
                        color: AppTheme.textSecondary, fontSize: 12)),
                trailing: const Icon(Icons.send_rounded,
                    color: AppTheme.accentGold, size: 20),
                onTap: () {
                  Navigator.pop(ctx);
                  _requestSwap(data['id']);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showAcceptDialog(int swapId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pilih Jadwal Pengganti Anda',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: AppTheme.textPrimary)),
            const SizedBox(height: 4),
            const Text(
                'Jadwal Anda yang dipilih akan ditukar dengan jadwal requester.',
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
            const SizedBox(height: 16),
            ..._mySwappableSchedules.map((s) {
              final data = s is Map<String, dynamic> ? s : {};
              final pt = data['prayer_type']?['name'] ?? '-';
              final d = data['date_formatted'] ?? data['date'] ?? '-';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40, height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.accentGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.swap_horiz_rounded,
                      color: AppTheme.accentGreen, size: 18),
                ),
                title: Text(pt,
                    style: const TextStyle(color: AppTheme.textPrimary)),
                subtitle: Text(d,
                    style: const TextStyle(
                        color: AppTheme.textSecondary, fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _respondSwap(swapId, 'accept',
                      targetScheduleId: data['id']);
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}
