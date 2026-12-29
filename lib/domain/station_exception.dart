/// Errors reported by a station repository. The UI shows [message] to the user.
class StationException implements Exception {
  final String message;
  const StationException(this.message);

  @override
  String toString() => message;
}

/// No answer within the expected time.
class StationTimeoutException extends StationException {
  const StationTimeoutException(super.message);
}

/// The station rejected the request (NACK or ACK with an error code).
class StationRejectedException extends StationException {
  /// Error code sent by the station (see MetosError), null if none was sent.
  final int? errorCode;
  const StationRejectedException(super.message, {this.errorCode});
}

/// The station firmware does not support the requested function.
class StationUnsupportedException extends StationException {
  const StationUnsupportedException(super.message);
}

/// The station is not connected (anymore).
class StationNotConnectedException extends StationException {
  const StationNotConnectedException([super.message = 'Station not connected']);
}
