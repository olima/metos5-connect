import 'package:flutter/material.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../../app/theme.dart';
import '../common/common_widgets.dart';

class SensorTestScreen extends StatefulWidget {
  final StationRepository station;

  const SensorTestScreen({
    super.key,
    required this.station,
  });

  @override
  State<SensorTestScreen> createState() => _SensorTestScreenState();
}

class _SensorTestScreenState extends State<SensorTestScreen>
    with SingleTickerProviderStateMixin {
  List<SensorMeas> _measurements = [];
  bool             _isLoading    = false;
  bool             _hasRun       = false;

  late AnimationController _pulseController;
  late Animation<double>   _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _formatUnit(SensorMeas meas) => meas.unit;

  String _formatShortName(SensorMeas meas) =>
      meas.shortName.isNotEmpty
          ? meas.shortName
          : "0x${meas.sensCode.toRadixString(16).toUpperCase()}";

  String _formatValue(SensorMeas meas) {
    if (!meas.isOk) return "--";
    final divFactor = meas.divFactor.clamp(1, 100000);
    if (divFactor > 1) {
      final divided = meas.rawValue / divFactor;
      int decimals = 0;
      int d = divFactor;
      while (d >= 10) { d ~/= 10; decimals++; }
      return divided.toStringAsFixed(decimals);
    }
    return meas.rawValue.toString();
  }

  // Detect battery sensor by sensCode 0x0007
  bool _isBattery(SensorMeas meas) => meas.sensCode == 0x0007;

  // Detect solar panel by sensCode 0x001E
  bool _isSolar(SensorMeas meas) => meas.sensCode == 0x001E;

  // Detect temperature/humidity by unit
  bool _isGauge(SensorMeas meas) =>
      meas.unit.contains('C') ||
      meas.unit.contains('%') ||
      meas.unit.contains('RH');

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _runTest() async {
    setState(() { _isLoading = true; _measurements = []; });
    _pulseController.repeat(reverse: true);
    try {
      final measurements = await widget.station.runSensorTest();
      _pulseController.stop();
      _pulseController.reset();
      if (!mounted) return;
      if (measurements.isEmpty) {
        showStatus("The station returned no measurements", success: false);
        Navigator.pop(context);
        return;
      }
      setState(() {
        _measurements = measurements;
        _isLoading    = false;
        _hasRun       = true;
      });
    } catch (e) {
      _pulseController.stop();
      _pulseController.reset();
      showStatus("Sensor test: $e", success: false);
      if (mounted) Navigator.pop(context);
    }
  }

  // ── Value widgets ─────────────────────────────────────────────────────────

  Widget _buildBatteryWidget(SensorMeas meas, bool isDark) {
    final mv   = meas.rawValue;
    final pct  = batteryPercent(mv);
    final color = batteryColor(pct);
    final fillW = (pct / 100 * 26).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Battery icon
        SizedBox(
          width: 38,
          height: 20,
          child: Stack(
            children: [
              // Body
              Positioned(
                left: 0, top: 2,
                child: Container(
                  width: 33,
                  height: 16,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: color, width: 1.5),
                  ),
                ),
              ),
              // Tip
              Positioned(
                right: 0, top: 7,
                child: Container(
                  width: 3,
                  height: 6,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(2),
                      bottomRight: Radius.circular(2),
                    ),
                  ),
                ),
              ),
              // Fill
              Positioned(
                left: 2, top: 4,
                child: Container(
                  width: fillW.toDouble(),
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          "$pct%",
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color),
        ),
        Text(
          "$mv mV",
          style: TextStyle(
              fontSize: 9,
              color: isDark ? kTextMutedDark : kTextMutedLight),
        ),
      ],
    );
  }

  Widget _buildSolarWidget(SensorMeas meas, bool isDark) {
    final mv    = meas.rawValue;
    final pct   = solarPercent(mv);
    final color = solarColor(pct);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          "$pct%",
          style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color),
        ),
        Text(
          "$mv mV",
          style: TextStyle(
              fontSize: 9,
              color: isDark ? kTextMutedDark : kTextMutedLight),
        ),
        const SizedBox(height: 4),
        Container(
          width: 64,
          height: 5,
          decoration: BoxDecoration(
            color: isDark ? kBorderDark : kBorderLight,
            borderRadius: BorderRadius.circular(3),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: pct / 100,
            child: Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGaugeWidget(SensorMeas meas, bool isDark) {
    final green = isDark ? kMetosGreenDark : kMetosGreen;
    final track = isDark ? kBorderDark : kBorderLight;
    final value = _formatValue(meas);
    final unit  = _formatUnit(meas);

    return SizedBox(
      width: 56,
      height: 38,
      child: CustomPaint(
        painter: _GaugePainter(
          progress: 0.6,
          color: green,
          trackColor: track,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: green,
                    ),
                  ),
                  TextSpan(
                    text: unit.isNotEmpty ? unit : "",
                    style: TextStyle(
                      fontSize: 8,
                      color: isDark ? kTextMutedDark : kTextMutedLight,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDefaultValueWidget(SensorMeas meas, bool isDark) {
    final green = isDark ? kMetosGreenDark : kMetosGreen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: _formatValue(meas),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: green,
                ),
              ),
              TextSpan(
                text: "  ${_formatUnit(meas)}",
                style: TextStyle(
                  fontSize: 10,
                  color: isDark ? kTextMutedDark : kTextMutedLight,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Card ──────────────────────────────────────────────────────────────────

  Widget _buildMeasCard(SensorMeas meas) {
    final isDark     = Theme.of(context).brightness == Brightness.dark;
    final green      = isDark ? kMetosGreenDark : kMetosGreen;
    final statusColor = meas.isOk ? green : kColorBad;
    final typeLabel  = meas.valueType < kValueTypeLabel.length
        ? kValueTypeLabel[meas.valueType]
        : "?";

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            // Channel badge
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: meas.isOk
                    ? (isDark ? kBadgeBgDark : kBadgeBgLight)
                    : kColorBad.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text("CH",
                      style: TextStyle(
                          fontSize: 7,
                          fontWeight: FontWeight.w700,
                          color: statusColor)),
                  Text("${meas.channel}",
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: statusColor)),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Name + type badge
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatShortName(meas),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: isDark ? kTextPrimaryDark : kTextPrimaryLight,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      typeLabel,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: green,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Value widget
            if (!meas.isOk)
              Text("Error",
                  style: TextStyle(
                      color: kColorBad, fontWeight: FontWeight.w700))
            else if (_isBattery(meas))
              _buildBatteryWidget(meas, isDark)
            else if (_isSolar(meas))
              _buildSolarWidget(meas, isDark)
            else if (_isGauge(meas))
              _buildGaugeWidget(meas, isDark)
            else
              _buildDefaultValueWidget(meas, isDark),
          ],
        ),
      ),
    );
  }

  // ── States ────────────────────────────────────────────────────────────────

  Widget _buildLoadingView() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ScaleTransition(
            scale: _pulseAnimation,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: green.withValues(alpha: 0.1),
                border: Border.all(color: green, width: 2),
              ),
              child: Icon(Icons.sensors, color: green, size: 36),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            "Running sensor test...",
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: green),
          ),
          const SizedBox(height: 6),
          Text(
            "This may take a few seconds",
            style: TextStyle(
                fontSize: 12,
                color: isDark ? kTextMutedDark : kTextMutedLight),
          ),
        ],
      ),
    );
  }

  Widget _buildIdleView() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.biotech,
              size: 72,
              color: isDark ? kTextMutedDark : kInactiveLight),
          const SizedBox(height: 16),
          Text(
            "No test results yet",
            style: TextStyle(
                fontSize: 15,
                color: isDark ? kTextMutedDark : kTextMutedLight),
          ),
          const SizedBox(height: 6),
          Text(
            "Press START TEST to measure all sensors",
            style: TextStyle(
                fontSize: 12,
                color: isDark ? kTextMutedDark : kTextMutedLight),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsView() {
    final isDark     = Theme.of(context).brightness == Brightness.dark;
    final errorCount = _measurements.where((m) => !m.isOk).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
          child: Row(
            children: [
              Text(
                "${_measurements.length} measurement${_measurements.length != 1 ? 's' : ''}",
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: isDark ? kTextMutedDark : kTextMutedLight,
                ),
              ),
              const Spacer(),
              if (errorCount > 0)
                Text(
                  "$errorCount error${errorCount != 1 ? 's' : ''}",
                  style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: kColorBad),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(top: 4, bottom: 100),
            itemCount: _measurements.length,
            itemBuilder: (_, i) => _buildMeasCard(_measurements[i]),
          ),
        ),
      ],
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Image.asset(
          kLogoAsset,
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
        ],
      ),
      body: _isLoading
          ? _buildLoadingView()
          : !_hasRun
              ? _buildIdleView()
              : _buildResultsView(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading ? null : _runTest,
        backgroundColor: _isLoading ? Colors.grey : kMetosGreen,
        icon: _isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.play_arrow, color: Colors.white),
        label: Text(
          _isLoading ? "TESTING..." : _hasRun ? "RUN AGAIN" : "START TEST",
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

// ── Gauge painter ─────────────────────────────────────────────────────────────
class _GaugePainter extends CustomPainter {
  final double progress;
  final Color  color;
  final Color  trackColor;

  const _GaugePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx     = size.width / 2;
    final cy     = size.height - 2;
    final radius = size.width / 2 - 3;
    const startAngle = 3.14159;
    const sweepAngle = 3.14159;

    final trackPaint = Paint()
      ..color       = trackColor
      ..style       = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap   = StrokeCap.round;

    final fillPaint = Paint()
      ..color       = color
      ..style       = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap   = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: radius),
      startAngle, sweepAngle, false, trackPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: radius),
      startAngle, sweepAngle * progress, false, fillPaint,
    );
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.progress != progress || old.color != color;
}