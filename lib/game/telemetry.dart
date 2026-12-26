/// Lightweight local telemetry tracker for soft-launch funnel metrics.
/// Attach [onEvent] to forward events to Firebase Analytics, PostHog, or any backend.
class TelemetryEvent {
  const TelemetryEvent({
    required this.name,
    required this.timestamp,
    this.properties = const {},
  });

  final String name;
  final DateTime timestamp;
  final Map<String, Object?> properties;
}

class GameTelemetry {
  GameTelemetry({this.onEvent});

  final void Function(TelemetryEvent event)? onEvent;
  final List<TelemetryEvent> _events = [];

  List<TelemetryEvent> get events => List.unmodifiable(_events);

  void track(String name, [Map<String, Object?> properties = const {}]) {
    final event = TelemetryEvent(
      name: name,
      timestamp: DateTime.now().toUtc(),
      properties: properties,
    );
    _events.add(event);
    if (_events.length > 250) {
      _events.removeAt(0);
    }
    onEvent?.call(event);
  }

  int count(String name) => _events.where((e) => e.name == name).length;
}
