import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'attendance_screen.dart';
import 'enrollment_screen.dart';

/// Home screen — main navigation hub.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();
  bool _isEnrolled = false; // Will be fetched from API/storage
  List<Map<String, dynamic>> _recentAttendance = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      // Fetch profile (enrollment status) and attendance history in parallel
      final results = await Future.wait([
        _apiService.getProfile().catchError((_) => <String, dynamic>{}),
        _apiService.getAttendanceHistory(limit: 5).catchError((_) => <Map<String, dynamic>>[]),
      ]);

      final profile = results[0] as Map<String, dynamic>;
      final history = results[1] as List<Map<String, dynamic>>;
      final user = profile['user'] as Map<String, dynamic>?;

      setState(() {
        _isEnrolled = user?['isEnrolled'] ?? false;
        _recentAttendance = history;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E21),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              _buildHeader(),
              const SizedBox(height: 20),

              // Enrollment warning banner
              if (!_isEnrolled && !_isLoading) _buildEnrollmentBanner(),

              const SizedBox(height: 12),

              // Action Cards
              _buildActionCards(),
              const SizedBox(height: 32),

              // Recent Attendance
              _buildRecentAttendance(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF6C63FF), Color(0xFF3B82F6)],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.face, color: Colors.white, size: 30),
        ),
        const SizedBox(width: 16),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sistem Absensi',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Face Recognition',
              style: TextStyle(
                color: Colors.white38,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEnrollmentBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.orangeAccent.withOpacity(0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orangeAccent.withOpacity(0.5), width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent, size: 26),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Wajah belum didaftarkan! Daftarkan wajah terlebih dahulu agar bisa absensi.',
              style: TextStyle(color: Colors.orangeAccent, fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EnrollmentScreen()),
              ).then((enrolled) {
                if (enrolled == true) setState(() => _isEnrolled = true);
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.orangeAccent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Daftar',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCards() {
    return Column(
      children: [
        // Check In Card
        _buildCard(
          icon: Icons.login,
          title: 'Absensi Masuk',
          subtitle: 'Verifikasi wajah + lokasi',
          color: const Color(0xFF3B82F6),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AttendanceScreen()),
            ).then((_) => _loadData());
          },
        ),
        const SizedBox(height: 16),

        // Enrollment Card
        _buildCard(
          icon: Icons.person_add,
          title: 'Daftarkan Wajah',
          subtitle: 'Ambil 3-5 foto wajah',
          color: const Color(0xFF10B981),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EnrollmentScreen()),
            ).then((enrolled) {
              if (enrolled == true) {
                setState(() => _isEnrolled = true);
              }
            });
          },
        ),
      ],
    );
  }

  Widget _buildCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1F36),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.3), width: 1),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white38, fontSize: 13),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: color, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentAttendance() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Riwayat Terbaru',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),

        if (_isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: Colors.blueAccent),
            ),
          )
        else if (_recentAttendance.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1F36),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Center(
              child: Text(
                'Belum ada riwayat absensi',
                style: TextStyle(color: Colors.white38),
              ),
            ),
          )
        else
          ...(_recentAttendance.map((record) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildAttendanceRow(record),
              ))),
      ],
    );
  }

  Widget _buildAttendanceRow(Map<String, dynamic> record) {
    final status = record['status'] ?? 'unknown';
    final statusColor = status == 'valid'
        ? Colors.greenAccent
        : status == 'suspicious'
            ? Colors.orangeAccent
            : Colors.redAccent;

    final createdAt = record['created_at'] ?? '';
    final score = record['similarity_score']?.toStringAsFixed(2) ?? '-';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1F36),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  createdAt.toString().substring(0, 16),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
                Text(
                  'Score: $score',
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              status.toString().toUpperCase(),
              style: TextStyle(
                color: statusColor,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
