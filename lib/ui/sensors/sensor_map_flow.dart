import 'package:flutter/material.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';

/// Asks the technician, rebuilds the station's sensor map (NEW_SENS_CFG) and
/// shows the result. Returns true if the map was rebuilt.
///
/// The station logs data and builds its sensor list from this map. Changing
/// the sensor settings does not update it; until it is rebuilt, the sensor
/// test (which measures directly) and the sensor list can disagree.
Future<bool> rebuildSensorMap(BuildContext context, StationRepository station,
    {bool afterSave = false}) async {
  final intro = afterSave
      ? 'The settings are saved, but the station keeps its current sensor map '
          '(the sensors it logs and lists) until the map is rebuilt.\n\n'
      : '';
  final ok = await confirm(
    context,
    title: afterSave ? 'Apply to the sensor map?' : 'Rebuild sensor map?',
    message: '${intro}The station checks all inputs and rebuilds the list of '
        'logged sensors. This can take up to a minute.\n\n'
        'If the connected sensors changed, records that were not uploaded '
        'yet are discarded.',
    action: 'Rebuild',
  );
  if (!ok || !context.mounted) return false;

  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          CircularProgressIndicator(),
          SizedBox(width: 20),
          Expanded(
            child: Text('Rebuilding the sensor map…\n'
                'The station is checking all inputs.'),
          ),
        ]),
      ),
    ),
  );

  SensorMapResult? result;
  Object? error;
  try {
    result = await station.rebuildSensorMap();
  } catch (e) {
    error = e;
  }
  navigator.pop(); // progress dialog
  if (error != null || result == null) {
    showStatus('Error: $error', success: false);
    return false;
  }
  if (!context.mounted) return true;

  final r = result;
  final sensors = '${r.sensorCount} entr${r.sensorCount == 1 ? 'y' : 'ies'} in the sensor map.';
  final String details;
  if (r.unchanged) {
    details = '$sensors The map is the same as before, no data was discarded.';
  } else if (r.discardedRecords > 0) {
    details = '$sensors ${r.discardedRecords} record${r.discardedRecords == 1 ? '' : 's'} '
        'that had not been uploaded yet were discarded.';
  } else {
    details = '$sensors No records were waiting for upload.';
  }
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(r.unchanged ? 'Sensor map unchanged' : 'New sensor map saved'),
      content: Text(details),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
      ],
    ),
  );
  return true;
}
