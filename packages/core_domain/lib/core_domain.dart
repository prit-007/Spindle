/// Pure Dart domain model for the music player.
library;

export 'src/contracts/audio_engine.dart';
export 'src/contracts/embedding_repository.dart';
export 'src/contracts/library_repository.dart';
export 'src/contracts/music_provider_plugin.dart';
export 'src/contracts/play_history_repository.dart';
export 'src/contracts/playlist_repository.dart';
export 'src/contracts/queue_repository.dart';
export 'src/errors/domain_exception.dart';
export 'src/models/lyrics.dart';
export 'src/models/playlist.dart';
export 'src/models/playback.dart';
export 'src/models/plugin.dart';
export 'src/models/queue.dart';
export 'src/models/track.dart';
export 'src/queue/playback_coordinator.dart';
export 'src/queue/queue_controller.dart';
export 'src/radio/radio_recommender.dart';
export 'src/search/semantic_search.dart';
export 'src/services/auto_eq_parser.dart';
export 'src/services/cue_sheet_parser.dart';
export 'src/services/metadata_cleaner.dart';
export 'src/services/multi_artist_parser.dart';
export 'src/sync/crdt_sync.dart';
