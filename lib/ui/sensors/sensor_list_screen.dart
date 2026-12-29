import 'package:flutter/material.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';
import '../../app/theme.dart';
import 'sensor_map_flow.dart';

class SensorListScreen extends StatefulWidget {
  final StationRepository station;
  const SensorListScreen({super.key, required this.station});

  @override
  State<SensorListScreen> createState() => _SensorListScreenState();
}

class _SensorListScreenState extends State<SensorListScreen> {
  List<SensorInfo> _sensors   = [];
  bool             _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSensors();
  }

  Future<void> _rebuildMap() async {
    if (await rebuildSensorMap(context, widget.station) && mounted) {
      await _loadSensors();
    }
  }

  Future<void> _loadSensors() async {
    setState(() => _isLoading = true);
    try {
      final sensors = await widget.station.getSensorList();
      if (mounted) setState(() => _sensors = sensors);
      if (sensors.isEmpty) {
        showStatus("No sensors found", success: false);
      }
    } catch (e) {
      showStatus("Error: $e", success: false);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildSectionLabel(String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color: isDark ? kTextMutedDark : kTextMutedLight,
        ),
      ),
    );
  }

  Widget _buildSensorCard(SensorInfo sensor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;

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
                color: isDark ? kBadgeBgDark : kBadgeBgLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "CH",
                    style: TextStyle(
                      fontSize: 7,
                      fontWeight: FontWeight.w700,
                      color: green,
                    ),
                  ),
                  Text(
                    "${sensor.channel}",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: green,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Name and attributes
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        sensor.shortName,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: isDark
                              ? kTextPrimaryDark
                              : kTextPrimaryLight,
                        ),
                      ),
                      if (sensor.isNegative) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                                color: Colors.blue.withValues(alpha: 0.3)),
                          ),
                          child: const Text(
                            "±",
                            style: TextStyle(
                                fontSize: 10, color: Colors.blue),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    sensor.attributes.label,
                    style: TextStyle(
                      fontSize: 10,
                      color: isDark ? kTextMutedDark : kTextMutedLight,
                    ),
                  ),
                ],
              ),
            ),

            // Unit and value size
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  sensor.unit.isNotEmpty ? sensor.unit : "-",
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: green,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  "${sensor.valSize * 8}-bit",
                  style: TextStyle(
                    fontSize: 9,
                    color: isDark ? kTextMutedDark : kTextMutedLight,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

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
          IconButton(
            icon: Icon(Icons.account_tree_outlined,
                color: isDark ? kMetosGreenDark : Colors.white),
            tooltip: "Rebuild sensor map",
            onPressed: _isLoading ? null : _rebuildMap,
          ),
          IconButton(
            icon: Icon(Icons.refresh,
                color: isDark ? kMetosGreenDark : Colors.white),
            tooltip: "Reload",
            onPressed: _isLoading ? null : _loadSensors,
          ),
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
          ? Center(
              child: CircularProgressIndicator(
                  color: isDark ? kMetosGreenDark : kMetosGreen))
          : _sensors.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.sensors_off,
                          size: 64,
                          color: isDark
                              ? kTextMutedDark
                              : kInactiveLight),
                      const SizedBox(height: 16),
                      Text(
                        "No sensors detected",
                        style: TextStyle(
                          fontSize: 16,
                          color: isDark
                              ? kTextMutedDark
                              : kTextMutedLight,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: kMetosGreen),
                        onPressed: _loadSensors,
                        icon: const Icon(Icons.refresh,
                            color: Colors.white),
                        label: const Text("Retry",
                            style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    _buildSectionLabel(
                        "${_sensors.length} sensor${_sensors.length != 1 ? 's' : ''} detected"),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.only(
                            top: 4, bottom: 24),
                        itemCount: _sensors.length,
                        itemBuilder: (context, index) =>
                            _buildSensorCard(_sensors[index]),
                      ),
                    ),
                  ],
                ),
    );
  }
}