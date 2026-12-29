import 'package:flutter/material.dart';
import '../utils/ble_protocol.dart';
import '../utils/app_theme.dart';
import '../main.dart';
import '../utils/snackbar.dart';

class SysInfoScreen extends StatefulWidget {
  final BleProtocol protocol;

  const SysInfoScreen({super.key, required this.protocol});

  @override
  State<SysInfoScreen> createState() => _SysInfoScreenState();
}

class _SysInfoScreenState extends State<SysInfoScreen> {
  SysInfo? _info;
  bool     _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /* Future<void> _load() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    for (int attempt = 1; attempt <= 3; attempt++) {
      final info = await widget.protocol.getSysInfo();
      if (!mounted) return;
      if (info != null) {
        setState(() {
          _info      = info;
          _isLoading = false;
        });
        return;
      }
      debugPrint("[SysInfo] attempt $attempt/3 failed");
      if (attempt < 3) await Future.delayed(const Duration(milliseconds: 500));
    }
    if (mounted) Navigator.pop(context);
  }*/

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final info = await widget.protocol.getSysInfo();
    if (!mounted) return;
    if (info == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _info      = info;
      _isLoading = false;
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  Widget _buildSection(String title, List<_InfoRow> rows, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 6),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: isDark ? kTextMutedDark : kTextMutedLight,
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: rows.asMap().entries.map((e) {
                final isLast = e.key == rows.length - 1;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Fixed width label column
                          SizedBox(
                            width: 140,
                            child: Text(
                              e.value.label,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? kTextMutedDark
                                    : kTextMutedLight,
                              ),
                            ),
                          ),
                          // Value takes remaining space, right-aligned
                          Expanded(
                            child: Text(
                              e.value.value,
                              textAlign: TextAlign.end,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? kTextPrimaryDark
                                    : kTextPrimaryLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isLast)
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: isDark ? kBorderDark : kBorderLight,
                      ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;

    return ScaffoldMessenger(
      key: Snackbar.snackBarKeyB,
      child: Scaffold(
        appBar: AppBar(
          title: Image.asset(
            'assets/cropped-METOS-by-Pessl-Instruments-white-PNG-2048x614.png',
            height: 28,
          ),
          iconTheme: IconThemeData(
              color: isDark ? kMetosGreenDark : Colors.white),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => themeNotifier.toggle(),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Icon(
                    isDark ? Icons.light_mode : Icons.dark_mode,
                    key: ValueKey(isDark),
                    color: isDark ? kMetosGreenDark : Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: _isLoading ? null : _load,
                child: Icon(Icons.refresh,
                    color: isDark ? kMetosGreenDark : Colors.white,
                    size: 22),
              ),
            ),
          ],
        ),
        body: _isLoading
            ? Center(
                child: CircularProgressIndicator(color: green),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Header badge ───────────────────────────────────────
                    Card(
                      margin: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: green.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(Icons.memory,
                                      color: green, size: 24),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _info!.deviceDesc.isNotEmpty
                                            ? _info!.deviceDesc
                                            : "Metos 5",
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: isDark
                                              ? kTextPrimaryDark
                                              : kTextPrimaryLight,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        "S/N: ${_info!.serial}",
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isDark
                                              ? kTextMutedDark
                                              : kTextMutedLight,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Divider(height: 1,
                                color: isDark ? kBorderDark : kBorderLight),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: (_info!.measRunning
                                        ? green
                                        : Colors.grey)
                                    .withOpacity(0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _info!.measRunning
                                          ? green
                                          : Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _info!.measRunning
                                        ? "Running"
                                        : "Stopped",
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: _info!.measRunning
                                          ? green
                                          : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── Firmware ───────────────────────────────────────────
                    _buildSection("Firmware", [
                      _InfoRow("Version",  _info!.fwVersion),
                      _InfoRow("Revision", _info!.fwRevision),
                    ], isDark),

                    // ── Hardware ───────────────────────────────────────────
                    _buildSection("Hardware", [
                      _InfoRow("HW Version", _info!.hwVersion),
                      _InfoRow("HW ID",      _info!.hwId),
                      _InfoRow("Device ID",  _info!.deviceId.toString()),
                    ], isDark),

                    // ── Scheduler ─────────────────────────────────────────
                    _buildSection("Scheduler", [
                      _InfoRow("Measure interval",
                          "${_info!.measInterval} sec"),
                      _InfoRow("Logging interval",
                          "${_info!.logInterval} sec"),
                      _InfoRow("Transmission interval",
                          "${_info!.transmitInterval} sec"),
                    ], isDark),

                    // ── GNSS ──────────────────────────────────────────────
                    if (_info!.gnssValid)
                      _buildSection("GNSS Position", [
                        _InfoRow("Latitude",
                            (_info!.latitude / 1e7).toStringAsFixed(6)),
                        _InfoRow("Longitude",
                            (_info!.longitude / 1e7).toStringAsFixed(6)),
                        _InfoRow("Altitude",
                            "${_info!.altitude} m"),
                      ], isDark)
                    else
                      _buildSection("GNSS Position", [
                        _InfoRow("Position", "Not available"),
                      ], isDark),
                  ],
                ),
              ),
      ),
    );
  }
}

class _InfoRow {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);
}