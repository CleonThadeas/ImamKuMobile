import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';

/// Halaman Pendapatan / Earnings — mirip aplikasi keuangan premium.
class FeeScreen extends StatefulWidget {
  const FeeScreen({super.key});

  @override
  State<FeeScreen> createState() => _FeeScreenState();
}

class _FeeScreenState extends State<FeeScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();

  bool _isLoading = true;
  Map<String, dynamic>? _feeData;
  String? _errorMessage;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
    _loadFees();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadFees() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final response = await _api.get('/fees');

    if (!mounted) return;

    if (response.success) {
      setState(() {
        _feeData = response.data;
        _isLoading = false;
      });
      _animController.forward(from: 0);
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
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off_rounded,
                size: 48,
                color: AppTheme.textMuted.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            Text(_errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadFees,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ]),
        ),
      );
    }

    final data = _feeData!;
    final totalFee = data['total_fee'] ?? 0;
    final mode = data['mode'] ?? '-';
    final season = data['season'];
    final schedules = data['schedules'] as List? ?? [];

    final modeLabel = mode == 'per_schedule'
        ? 'Per Waktu Sholat'
        : mode == 'per_day'
            ? 'Per Hari'
            : mode.toString();

    return FadeTransition(
      opacity: _fadeAnimation,
      child: RefreshIndicator(
        onRefresh: _loadFees,
        color: AppTheme.accentGold,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ── Hero Balance Card ────────────────────────────────
            _buildBalanceCard(totalFee, season),
            const SizedBox(height: 14),

            // ── Quick Stats Row ──────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _buildMiniStat(
                    icon: Icons.check_circle_rounded,
                    label: 'Jadwal Tuntas',
                    value: '${schedules.length}',
                    color: AppTheme.accentGreen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMiniStat(
                    icon: Icons.calculate_rounded,
                    label: 'Metode Hitung',
                    value: modeLabel,
                    color: AppTheme.accentBlue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // ── Transparency Banner ──────────────────────────────
            _buildTransparencyBanner(season),
            const SizedBox(height: 20),

            // ── Detail Header ────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Rincian Riwayat Jadwal & Fee',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.accentGold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('${schedules.length} item',
                      style: const TextStyle(
                          color: AppTheme.accentGold,
                          fontSize: 11,
                          fontWeight: FontWeight.w500)),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // ── Detail List ──────────────────────────────────────
            if (schedules.isEmpty)
              _buildEmptyState()
            else
              ...schedules
                  .asMap()
                  .entries
                  .map((entry) => _buildFeeItem(entry.value, entry.key + 1)),

            // ── Bottom Total Bar ─────────────────────────────────
            if (schedules.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppTheme.accentGold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppTheme.accentGold.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('TOTAL AKUMULASI',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppTheme.textSecondary)),
                    Text('Rp ${_formatCurrency(totalFee)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            color: AppTheme.accentGold)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ── Hero Balance Card ─────────────────────────────────────────
  Widget _buildBalanceCard(dynamic totalFee, Map<String, dynamic>? season) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1a1a2e),
            Color(0xFF16213e),
            Color(0xFF0f3460),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.accentGold.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accentGold.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // Wallet icon with glow
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppTheme.accentGold.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.accentGold.withValues(alpha: 0.2),
                  blurRadius: 16,
                ),
              ],
            ),
            child: const Icon(Icons.account_balance_wallet_rounded,
                color: AppTheme.accentGold, size: 28),
          ),
          const SizedBox(height: 16),
          const Text('Total Akumulasi Fee Terkumpul',
              style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Text(
            'Rp ${_formatCurrency(totalFee)}',
            style: const TextStyle(
              color: AppTheme.accentGold,
              fontWeight: FontWeight.w800,
              fontSize: 32,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Estimasi pendapatan dari absensi "Approved"',
            style: TextStyle(
                color: AppTheme.textMuted.withValues(alpha: 0.7),
                fontSize: 11),
            textAlign: TextAlign.center,
          ),
          if (season != null) ...[
            const SizedBox(height: 12),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.accentGold.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: AppTheme.accentGold.withValues(alpha: 0.2)),
              ),
              child: Text(
                season['name'] ?? 'Season Aktif',
                style: const TextStyle(
                    color: AppTheme.accentGold,
                    fontSize: 12,
                    fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Mini Stat Card ────────────────────────────────────────────
  Widget _buildMiniStat({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(label,
                    style: const TextStyle(
                        color: AppTheme.textMuted, fontSize: 10)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Transparency Banner ───────────────────────────────────────
  Widget _buildTransparencyBanner(Map<String, dynamic>? season) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.accentGreen.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.accentGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.verified_rounded,
                color: AppTheme.accentGreen, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Transparansi Pembayaran',
                    style: TextStyle(
                        color: AppTheme.accentGreen,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
                const SizedBox(height: 3),
                Text(
                  'Nilai dikalkulasi otomatis berdasarkan harga insentif yang diresmikan pihak Masjid untuk season ${season?['name'] ?? 'aktif'}.',
                  style: TextStyle(
                      color: AppTheme.textSecondary.withValues(alpha: 0.8),
                      fontSize: 11,
                      height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Fee Detail Item ───────────────────────────────────────────
  Widget _buildFeeItem(dynamic item, int number) {
    final data = item is Map<String, dynamic> ? item : {};
    final date = data['date_formatted'] ?? data['date'] ?? '-';
    final prayerType = data['prayer_type'] ?? '-';
    final feeAmount = data['fee_amount'] ?? 0;
    final notes = data['notes'];

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.dividerColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          // Number badge
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text('$number',
                  style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w600,
                      fontSize: 12)),
            ),
          ),
          const SizedBox(width: 12),

          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  // Date
                  Text(date,
                      style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13)),
                  const SizedBox(width: 8),
                  // Prayer type badge
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.accentBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(prayerType,
                        style: const TextStyle(
                            color: AppTheme.accentBlue,
                            fontSize: 10,
                            fontWeight: FontWeight.w600)),
                  ),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.accentGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text('Approved',
                        style: TextStyle(
                            color: AppTheme.accentGreen,
                            fontSize: 9,
                            fontWeight: FontWeight.w600)),
                  ),
                  if (notes != null && notes.toString().isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('• $notes',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppTheme.textMuted, fontSize: 10)),
                    ),
                  ],
                ]),
              ],
            ),
          ),

          // Amount
          Text(
            '+Rp ${_formatCurrency(feeAmount)}',
            style: const TextStyle(
              color: AppTheme.accentGold,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  // ── Empty State ───────────────────────────────────────────────
  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(Icons.receipt_long_rounded,
              size: 56, color: AppTheme.textMuted.withValues(alpha: 0.3)),
          const SizedBox(height: 14),
          const Text('Belum Ada Jadwal Yang Selesai',
              style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          const Text(
            'Jadwal yang divalidasi admin akan\nterekapitulasi di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // ── Currency Formatter ────────────────────────────────────────
  String _formatCurrency(dynamic amount) {
    final num val = amount is num ? amount : 0;
    final str = val.toInt().toString();
    final result = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) result.write('.');
      result.write(str[i]);
    }
    return result.toString();
  }
}
