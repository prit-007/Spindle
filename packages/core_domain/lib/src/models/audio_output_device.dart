/// A physical or virtual audio output device reported by the playback backend
/// (e.g. `pipewire/...`, `wasapi/...`, `coreaudio/...`, or `auto`).
final class AudioOutputDevice {
  const AudioOutputDevice({required this.id, required this.description});

  final String id;
  final String description;

  @override
  bool operator ==(Object other) =>
      other is AudioOutputDevice &&
      other.id == id &&
      other.description == description;

  @override
  int get hashCode => Object.hash(id, description);
}
