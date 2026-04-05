import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import 'package:intl/intl.dart';

/// Halaman Jadwal Imam — Versi Grid Lengkap (seperti Web).
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final _api = ApiService();

  bool _isLoading = true;
  String? _errorMessage;

  Map<String, dynamic> _gridData = {};
  List<dynamic> _prayerTypes = [];
  int _currentUserId = 0;

  @override
  void initState() {
    super.initState();
    _loadUser();
    _loadSchedules();
  }

  Future<void> _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userStr = prefs.getString('user_data');
    if (userStr != null) {
      final userDecoded = jsonDecode(userStr);
      _currentUserId = userDecoded['id'] ?? 0;
    }
  }

  Future<void> _loadSchedules() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final response = await _api.get('/schedules/grid');

    if (!mounted) return;

    if (response.success) {
      final data = response.data;
      setState(() {
        _gridData = data['schedules'] ?? {};
        _prayerTypes = data['prayer_types'] ?? [];
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMessage = response.message;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: AppTheme.accentGold));
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.cloud_off_rounded,
              size: 48, color: AppTheme.textMuted.withValues(alpha: 0.5)),
          const SizedBox(height: 12),
          Text(_errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadSchedules,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba Lagi'),
          ),
        ]),
      );
    }

    if (_gridData.isEmpty || _prayerTypes.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.event_note_rounded,
              size: 56, color: AppTheme.textMuted.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          const Text('Tidak ada jadwal',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 14)),
        ]),
      );
    }

    // Sort dates
    final dates = _gridData.keys.toList()..sort();

    return RefreshIndicator(
      onRefresh: _loadSchedules,
      color: AppTheme.accentGold,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Header / Title ──
          Row(
            children: [
              const Icon(Icons.calendar_month_rounded, color: AppTheme.textPrimary),
              const SizedBox(width: 8),
              Text('Jadwal Lengkap',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
            ],
          ),
          const SizedBox(height: 6),
          const Text('Ramadhan Kareem — Jadwal Anda ditandai dengan highlight',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          const SizedBox(height: 24),

          // ── Legenda ──
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text('LEGENDA: ',
                    style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2)),
                const SizedBox(width: 8),
                _buildLegendItem('Anda', AppTheme.accentBlue, isMe: true),
                ..._buildDynamicLegend(),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── The Grid ──
          Container(
            decoration: BoxDecoration(
              color: AppTheme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.dividerColor.withValues(alpha: 0.5)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: DataTable(
                  horizontalMargin: 16,
                  columnSpacing: 12,
                  headingRowColor:
                      WidgetStatePropertyAll(AppTheme.surfaceColor),
                  dividerThickness: 0.5,
                  headingTextStyle: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8),
                  columns: _buildColumns(),
                  rows: _buildRows(dates),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // Dynamic Legend Extractor
  List<Widget> _buildDynamicLegend() {
    Map<int, String> uniqueImams = {};
    for (var date in _gridData.values) {
      if (date is List) {
        for (var item in date) {
          final imam = item['imam'];
          if (imam != null && imam['id'] != _currentUserId) {
            uniqueImams[imam['id']] = imam['name'];
          }
        }
      }
    }

    List<Widget> legends = [];
    final colors = [AppTheme.accentGreen, AppTheme.accentGold];
    int colorIdx = 0;
    
    uniqueImams.forEach((id, name) {
      legends.add(const SizedBox(width: 8));
      legends.add(_buildLegendItem(name, colors[colorIdx % colors.length]));
      colorIdx++;
    });

    return legends;
  }

  Widget _buildLegendItem(String text, Color color, {bool isMe = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isMe ? color : color.withValues(alpha: 0.4)),
      ),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  // ── Build Columns (Tanggal + Prayer Types) ──
  List<DataColumn> _buildColumns() {
    List<DataColumn> cols = [
      const DataColumn(label: Text('TANGGAL')),
    ];

    for (var pt in _prayerTypes) {
      cols.add(DataColumn(
        label: Text((pt['name'] ?? '').toUpperCase()),
      ));
    }
    return cols;
  }

  // ── Build Rows ──
  List<DataRow> _buildRows(List<String> dates) {
    return dates.map((dateStr) {
      DateTime dt;
      try {
        dt = DateTime.parse(dateStr);
      } catch (_) {
        dt = DateTime.now();
      }

      final label1 = DateFormat('dd/MM').format(dt);
      final label2 = DateFormat('EEE').format(dt); // Mon, Tue, etc.

      // Map prayer schedules for this date
      final items = _gridData[dateStr] as List? ?? [];
      Map<int, dynamic> schedulesByPrayerType = {};
      for (var item in items) {
        final ptId = item['prayer_type']?['id'];
        if (ptId != null) schedulesByPrayerType[ptId] = item;
      }

      // Build Cells
      List<DataCell> cells = [
        DataCell(
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label1,
                  style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13)),
              Text(label2,
                  style: const TextStyle(
                      color: AppTheme.textMuted, fontSize: 11)),
            ],
          ),
        ),
      ];

      for (var pt in _prayerTypes) {
        final schedule = schedulesByPrayerType[pt['id']];
        cells.add(DataCell(_buildScheduleCell(schedule)));
      }

      return DataRow(cells: cells);
    }).toList();
  }

  // ── Build Cell Content ──
  Widget _buildScheduleCell(dynamic schedule) {
    if (schedule == null || schedule['imam'] == null) {
      return const Center(
          child: Text('—', style: TextStyle(color: AppTheme.textMuted)));
    }

    final user = schedule['imam'];
    final userId = user['id'];
    final userName = user['name'] ?? 'Imam';
    final isMe = _currentUserId == userId;

    final attendance = schedule['attendance'];
    bool isDone = attendance != null && attendance['status'] == 'approved';

    // We can pick a dynamic color for other imams based on ID just like legend
    final colors = [AppTheme.accentGreen, AppTheme.accentGold];
    Color baseColor = isMe ? AppTheme.accentBlue : colors[userId % colors.length];
    
    if (!isMe && isDone) {
      baseColor = AppTheme.textMuted; 
    }

    return Center(
      child: Container(
        constraints: const BoxConstraints(minWidth: 80, minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isMe
              ? baseColor.withValues(alpha: 0.15)
              : baseColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isMe ? baseColor : baseColor.withValues(alpha: 0.3),
            width: isMe ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isMe) ...[
                  Icon(Icons.circle, size: 6, color: baseColor),
                  const SizedBox(width: 4),
                ],
                Text(
                  userName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: baseColor,
                      fontSize: 11,
                      fontWeight: isMe ? FontWeight.w700 : FontWeight.w600),
                ),
              ],
            ),
            if (isDone) ...[
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('Selesai',
                    style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 9,
                        letterSpacing: 0.5)),
              ),
            ]
          ],
        ),
      ),
    );
  }
}
