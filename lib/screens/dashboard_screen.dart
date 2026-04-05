import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// Dashboard Imam — Sesuai referensi web: greeting, waktu server, jadwal mendatang dengan fitur action (check-in/swap).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _api = ApiService();

  bool _isLoading = true;
  Map<String, dynamic>? _dashboardData;
  String? _errorMessage;
  String _imamName = 'Imam';

  late Timer _clockTimer;
  DateTime _currentTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadUser();
    _loadDashboard();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() => _currentTime = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userStr = prefs.getString('user_data');
    if (userStr != null) {
      final user = jsonDecode(userStr);
      setState(() {
        _imamName = user['name'] ?? 'Imam';
      });
    }
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final response = await _api.get('/dashboard');

    if (!mounted) return;

    if (response.success) {
      setState(() {
        _dashboardData = response.data;
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMessage = response.message;
        _isLoading = false;
      });
    }
  }

  // ── Action Check-in (dipindah dari Schedule) ──
  Future<void> _handleCheckIn(int scheduleId) async {
    final picker = ImagePicker();
    final photo = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1280,
      imageQuality: 80,
    );

    if (photo == null || !mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          color: AppTheme.cardColor,
          child: Padding(
            padding: EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppTheme.accentGold),
                SizedBox(height: 16),
                Text('Mengunggah foto...',
                    style: TextStyle(color: AppTheme.textSecondary)),
              ],
            ),
          ),
        ),
      ),
    );

    final response = await _api.postMultipart(
      '/schedules/$scheduleId/attendance',
      fields: {},
      filePath: photo.path,
      fileFieldName: 'proof_photo',
    );

    if (!mounted) return;
    Navigator.pop(context); // Close dialog

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(response.message),
      backgroundColor:
          response.success ? AppTheme.accentGreen : AppTheme.accentRed,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));

    if (response.success) _loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _dashboardData == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.accentGold),
      );
    }

    if (_errorMessage != null && _dashboardData == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 64, color: AppTheme.textMuted),
            const SizedBox(height: 16),
            Text(_errorMessage!, style: const TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _loadDashboard, child: const Text('Coba Lagi')),
          ],
        ),
      );
    }

    final data = _dashboardData ?? {};
    final season = data['season'];
    
    // Filtering logic as requested by user:
    // Hapus (filter out) jadwal yang berganti hari (kemarin) DAN sudah selesai (attendance approved).
    // Jadwal terbaru (date terdekat / descending) di bagian atas.
    List schedules = data['upcoming_schedules'] as List? ?? [];
    
    final today = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(today);

    schedules = schedules.where((s) {
      final scheduleDate = s['date'];
      final attendance = s['attendance'];
      final isDone = attendance != null && attendance['status'] == 'approved';

      // Jika jadwal ada di masa lalu (sebelum hari ini) dan SUDAH selesai, jangan tampilkan.
      if (scheduleDate != null && scheduleDate.compareTo(todayStr) < 0 && isDone) {
        return false;
      }
      return true;
    }).toList();

    // Sort jadwal terbaru di bagian atas (descending)
    schedules.sort((a, b) {
      final dateA = a['date'] ?? '';
      final dateB = b['date'] ?? '';
      return dateB.compareTo(dateA); 
    });

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      color: AppTheme.accentGold,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Header Section (Greeting + Clock) ──
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > 500) {
                // Tablet/Landscape mode
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildGreeting(season)),
                    _buildClockSection(),
                  ],
                );
              }
              // Normal Phone mode
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildGreeting(season),
                  const SizedBox(height: 16),
                  _buildClockSection(),
                ],
              );
            },
          ),
          const SizedBox(height: 24),

          // ── Upcoming Schedules Panel ──
          Container(
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.dividerColor.withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded,
                          color: AppTheme.textPrimary, size: 20),
                      const SizedBox(width: 8),
                      Text('Jadwal Saya (Mendatang)',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              )),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppTheme.dividerColor),
                if (schedules.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Text('Belum ada jadwal.',
                          style: TextStyle(color: AppTheme.textMuted)),
                    ),
                  )
                else
                  _buildScheduleTable(schedules),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ── Build Greeting ──
  Widget _buildGreeting(Map<String, dynamic>? season) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Assalamu'alaikum, $_imamName",
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.dark_mode_rounded,
                color: AppTheme.accentGold, size: 16),
            const SizedBox(width: 6),
            Text(
              DateFormat('EEEE, dd MMMM yyyy').format(_currentTime),
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 14,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.accentGold.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.accentGold.withValues(alpha: 0.2)),
          ),
          child: Text(
            season?['name'] ?? 'Ramadhan Kareem',
            style: const TextStyle(
              color: AppTheme.accentGold,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ── Build Realtime Clock ──
  Widget _buildClockSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildAnalogClock(),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('HH:mm:ss').format(_currentTime) + ' WIB',
                style: const TextStyle(
                  color: AppTheme.accentGold,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'WAKTU SERVER TERKINI',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Build Analog Clock Face ──
  Widget _buildAnalogClock() {
    return SizedBox(
      width: 48,
      height: 48,
      child: CustomPaint(
        painter: _AnalogClockPainter(_currentTime, AppTheme.accentGold),
      ),
    );
  }

  // ── Build Schedule Table List ──
  Widget _buildScheduleTable(List schedules) {
    return Column(
      children: schedules.map((schedule) {
        final Map<String, dynamic> data = schedule is Map ? Map<String, dynamic>.from(schedule) : {};
        final date = data['date_formatted'] ?? data['date'] ?? '-';
        final day = DateFormat('EEEE').format(DateTime.parse(data['date'] ?? DateTime.now().toString()));
        final prayerType = data['prayer_type']?['name'] ?? '-';
        final attendance = data['attendance'];
        final canCheckIn = data['can_check_in'] == true;
        
        // Cek status
        bool isDone = attendance != null && attendance['status'] == 'approved';
        bool isPending = attendance != null && attendance['status'] == 'pending';

        return Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppTheme.dividerColor)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Kolom Tanggal
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(date,
                        style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                  ],
                ),
              ),
              // Kolom Hari
              Expanded(
                flex: 2,
                child: Text(day,
                    style: const TextStyle(
                        color: AppTheme.textSecondary, fontSize: 13)),
              ),
              // Kolom Sholat
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.accentGold.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.accentGold.withValues(alpha: 0.2)),
                    ),
                    child: Text(prayerType,
                        style: const TextStyle(
                            color: AppTheme.accentGold,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
              // Kolom Aksi
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _buildActionBtn(data, isDone, isPending, canCheckIn),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildActionBtn(Map<String, dynamic> data, bool isDone, bool isPending, bool canCheckIn) {
    if (isDone || isPending) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isDone ? AppTheme.accentGreen : AppTheme.accentGold,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(isDone ? 'Selesai' : 'Pending',
            style: const TextStyle(
                color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
      );
    }

    if (canCheckIn) {
      return InkWell(
        onTap: () => _handleCheckIn(data['id']),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.accentGreen.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: AppTheme.accentGreen.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2))
            ],
          ),
          child: const Text('Check In',
              style: TextStyle(
                  color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      );
    }

    return InkWell(
      onTap: () {
        // Pindah ke tab swap
        // (Bisa memanggil callback dari parent shell, sementara route dummy)
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.dividerColor),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.swap_calls_rounded, color: AppTheme.textMuted, size: 14),
            SizedBox(width: 4),
            Text('Swap',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

// ── Analog Clock Painter ──
class _AnalogClockPainter extends CustomPainter {
  final DateTime time;
  final Color color;

  _AnalogClockPainter(this.time, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2;

    // Face
    final facePaint = Paint()
      ..color = color.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, facePaint);

    final borderPaint = Paint()
      ..color = color.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, borderPaint);

    // Hands
    final secPaint = Paint()
      ..color = AppTheme.accentRed
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    final minPaint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final hrPaint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    void drawHand(double value, double length, Paint paint) {
      final angle = value * 2 * pi - pi / 2;
      final x = center.dx + cos(angle) * length;
      final y = center.dy + sin(angle) * length;
      canvas.drawLine(center, Offset(x, y), paint);
    }

    drawHand(time.hour % 12 / 12 + time.minute / 720, radius * 0.45, hrPaint);
    drawHand(time.minute / 60, radius * 0.65, minPaint);
    drawHand(time.second / 60, radius * 0.8, secPaint);

    // Center dot
    canvas.drawCircle(
        center, 2, Paint()..color = color.withValues(alpha: 0.8));
  }

  @override
  bool shouldRepaint(covariant _AnalogClockPainter oldDelegate) =>
      oldDelegate.time != time;
}
