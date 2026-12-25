import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:background_downloader/background_downloader.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:convert';
import 'models.dart';
import 'utils/noise_generator.dart';

const String kThemeKey = 'theme_key';
const String kVolumesKey = 'volumes_key';
const String kHiddenTilesKey = 'hidden_tiles_key';
const String kTileOrderKey = 'tile_order_key';
const String kCustomTracksKey = 'custom_tracks_key';
const String kTrackOverridesKey =
    'track_overrides_key'; // For customized icons/colors
const String kShowSourceBadgesKey = 'show_source_badges_key';
const String kShowDebugLogsKey = 'show_debug_logs_key';
const String kLastSessionKey = 'last_session_key';
const String kFavoritesKey = 'favorites_key';
const String kDownloadedIdsKey = 'downloaded_ids_key';
const String kSampleIdsKey = 'sample_ids_key';
const String kOneHourIdsKey = 'one_hour_ids_key';

// Session State Model
class SessionState {
  final List<String> playingTrackIds;
  final Map<String, double> volumes;
  final DateTime savedAt;

  SessionState({
    required this.playingTrackIds,
    required this.volumes,
    required this.savedAt,
  });

  Map<String, dynamic> toJson() => {
        'playingTrackIds': playingTrackIds,
        'volumes': volumes,
        'savedAt': savedAt.toIso8601String(),
      };

  factory SessionState.fromJson(Map<String, dynamic> json) => SessionState(
        playingTrackIds: List<String>.from(json['playingTrackIds']),
        volumes: Map<String, double>.from(json['volumes']),
        savedAt: DateTime.parse(json['savedAt']),
      );
}

// Favorite Preset Model
class FavoritePreset {
  final String id;
  final String name;
  final List<String> trackIds;
  final Map<String, double> volumes;
  final DateTime createdAt;
  final DateTime? lastUsed;

  FavoritePreset({
    required this.id,
    required this.name,
    required this.trackIds,
    required this.volumes,
    required this.createdAt,
    this.lastUsed,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'trackIds': trackIds,
        'volumes': volumes,
        'createdAt': createdAt.toIso8601String(),
        'lastUsed': lastUsed?.toIso8601String(),
      };

  factory FavoritePreset.fromJson(Map<String, dynamic> json) => FavoritePreset(
        id: json['id'],
        name: json['name'],
        trackIds: List<String>.from(json['trackIds']),
        volumes: Map<String, double>.from(json['volumes']),
        createdAt: DateTime.parse(json['createdAt']),
        lastUsed:
            json['lastUsed'] != null ? DateTime.parse(json['lastUsed']) : null,
      );

  FavoritePreset copyWith({String? name, DateTime? lastUsed}) => FavoritePreset(
        id: id,
        name: name ?? this.name,
        trackIds: trackIds,
        volumes: volumes,
        createdAt: createdAt,
        lastUsed: lastUsed ?? this.lastUsed,
      );
}

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  // Theme
  String _currentTheme = 'earth';
  String get currentTheme => _currentTheme;

  // Tracks
  List<Track> _visibleTracks = [];
  List<Track> get visibleTracks => _visibleTracks;
  List<Track> _customTracks = [];
  Map<String, Track> _trackOverrides = {}; // id -> mutated track copy

  // Multiple Audio Players for simultaneous playback
  final Map<String, AudioPlayer> _players = {};
  final Map<String, double> _volumes = {};

  // Downloads
  final Set<String> _activeDownloads = {};
  final Map<String, double> _downloadProgress = {}; // 0.0 to 1.0
  final Set<String> _downloadedIds = {}; // Track IDs (full)
  final Set<String> _sampleIds = {}; // Track IDs (sample)
  final Set<String> _oneHourIds = {}; // Track IDs (1hr version)
  final Map<String, Task> _downloadTasks = {}; // Background download tasks

  // Loading states for playing
  final Set<String> _loadingTracks = {};

  // Edit Mode
  bool _editMode = false;
  bool get editMode => _editMode;
  final List<String> _tileOrder = [];
  List<String> get tileOrder => _tileOrder;
  Set<String> _hiddenTiles = {};
  Set<String> get hiddenTiles => _hiddenTiles;

  // Sleep Timer
  Timer? _sleepTimer;
  DateTime? _sleepTimerEnd;

  // Health Check Timer
  Timer? _healthCheckTimer;
  String get sleepTimerStatus {
    if (_sleepTimerEnd == null) return '';
    final remaining = _sleepTimerEnd!.difference(DateTime.now());
    if (remaining.isNegative) return '';
    return 'Stopping in ${remaining.inMinutes + 1} min';
  }

  // Logs
  final List<String> _logs = [];
  List<String> get logs => List.unmodifiable(_logs);
  bool _showDebugLogs = false; // Default to false

  bool get showDebugLogs => _showDebugLogs;

  bool _showSourceBadges = false;
  bool get showSourceBadges => _showSourceBadges;

  void addLog(String message) {
    print(message); // Still print to console
    final timestamp = DateTime.now().toIso8601String().substring(11, 19);
    _logs.insert(0, "[$timestamp] $message");
    if (_logs.length > 50) _logs.removeLast();
    notifyListeners();
  }

  void toggleDebugLogs() {
    _showDebugLogs = !_showDebugLogs;
    SharedPreferences.getInstance()
        .then((p) => p.setBool(kShowDebugLogsKey, _showDebugLogs));
    notifyListeners();
  }

  void toggleSourceBadges(bool value) {
    _showSourceBadges = value;
    SharedPreferences.getInstance()
        .then((p) => p.setBool(kShowSourceBadgesKey, value));
    notifyListeners();
  }

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  // Session State
  SessionState? _lastSession;
  SessionState? get lastSession => _lastSession;

  // Computed getters for session management
  bool get hasPlayingTracks => _players.isNotEmpty;

  bool get hasLastSession =>
      _lastSession != null && _lastSession!.playingTrackIds.isNotEmpty;

  // Track IDs that were playing when stop was pressed (for resume)
  List<String> _stoppedTrackIds = [];
  Map<String, double> _stoppedVolumes = {};

  bool get hasStoppedTracks => _stoppedTrackIds.isNotEmpty;

  // Favorites State
  List<FavoritePreset> _favorites = [];
  List<FavoritePreset> get favorites => List.unmodifiable(_favorites);

  // Init
  AppState() {
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _healthCheckTimer?.cancel();
    _sleepTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _saveSessionState();
    }
  }

  Future<void> _init() async {
    try {
      addLog('Starting initialization...');

      // Audio session - wrap in try-catch as it can fail on some Android devices
      try {
        final session = await AudioSession.instance;
        await session.configure(const AudioSessionConfiguration.music());
        addLog('Audio session configured');
      } catch (e) {
        addLog('Audio session config failed (non-fatal): $e');
        // Continue anyway - audio will still work
      }

      // Initialize background downloader
      try {
        // Wait for downloader to be ready
        await FileDownloader().ready;
        addLog('Background downloader ready');

        // Configure background downloader
        await FileDownloader().configure(
          globalConfig: [
            (Config.requestTimeout, const Duration(seconds: 100)),
          ],
          androidConfig: [
            (Config.runInForeground, Config.always),
          ],
        );

        // Register callbacks for background progress
        FileDownloader().registerCallbacks(
          taskProgressCallback: _onDownloadProgress,
          taskStatusCallback: _onDownloadStatus,
        );

        // Restore any existing download states
        await _restoreDownloadStates();

        addLog('Background downloader configured');
      } catch (e) {
        addLog('Background downloader setup failed (non-fatal): $e');
      }

      // Load persisted state
      final prefs = await SharedPreferences.getInstance();
      _currentTheme = prefs.getString(kThemeKey) ?? 'earth';
      _showSourceBadges = prefs.getBool(kShowSourceBadgesKey) ?? false;
      _showDebugLogs = prefs.getBool(kShowDebugLogsKey) ?? false;
      addLog('Loaded preferences');

      // Load Custom Tracks
      final customTracksJson = prefs.getString(kCustomTracksKey);
      if (customTracksJson != null) {
        try {
          final List<dynamic> decoded = jsonDecode(customTracksJson);
          _customTracks = decoded.map((j) => Track.fromJson(j)).toList();
          addLog('Loaded ${_customTracks.length} custom tracks');
        } catch (e) {
          addLog('Error loading custom tracks: $e');
        }
      }

      // Load Overrides
      final overridesJson = prefs.getString(kTrackOverridesKey);
      if (overridesJson != null) {
        try {
          final Map<String, dynamic> decoded = jsonDecode(overridesJson);
          _trackOverrides =
              decoded.map((key, value) => MapEntry(key, Track.fromJson(value)));
          addLog('Loaded ${_trackOverrides.length} track overrides');
        } catch (e) {
          addLog('Error loading overrides: $e');
        }
      }

      // Load Hidden Tiles
      final hiddenJson = prefs.getString(kHiddenTilesKey);
      if (hiddenJson != null) {
        try {
          _hiddenTiles = Set<String>.from(jsonDecode(hiddenJson));
          addLog('Loaded ${_hiddenTiles.length} hidden tiles');
        } catch (e) {
          addLog('Error loading hidden tiles: $e');
        }
      }

      // Load Volumes
      final volumesJson = prefs.getString(kVolumesKey);
      if (volumesJson != null) {
        try {
          final Map<String, dynamic> decoded = jsonDecode(volumesJson);
          _volumes.addAll(
              decoded.map((k, v) => MapEntry(k, (v as num).toDouble())));
          addLog('Loaded ${_volumes.length} volume settings');
        } catch (e) {
          addLog('Error loading volumes: $e');
        }
      }

      // Load Last Session
      final sessionJson = prefs.getString(kLastSessionKey);
      if (sessionJson != null) {
        try {
          _lastSession = SessionState.fromJson(jsonDecode(sessionJson));
          addLog(
              'Loaded last session: ${_lastSession!.playingTrackIds.length} tracks');
        } catch (e) {
          addLog('Error loading last session: $e');
        }
      }

      // Load Tile Order
      final orderJson = prefs.getString(kTileOrderKey);
      if (orderJson != null) {
        try {
          _tileOrder.addAll(List<String>.from(jsonDecode(orderJson)));
          addLog('Loaded tile order: ${_tileOrder.length} tiles');
        } catch (e) {
          addLog('Error loading tile order: $e');
        }
      }

      // Load Favorites
      final favoritesJson = prefs.getString(kFavoritesKey);
      if (favoritesJson != null) {
        try {
          final List<dynamic> decoded = jsonDecode(favoritesJson);
          _favorites = decoded.map((j) => FavoritePreset.fromJson(j)).toList();
          addLog('Loaded ${_favorites.length} favorites');
        } catch (e) {
          addLog('Error loading favorites: $e');
        }
      }

      // Load persisted download IDs first
      final downloadedIdsJson = prefs.getString(kDownloadedIdsKey);
      if (downloadedIdsJson != null) {
        try {
          _downloadedIds
              .addAll(Set<String>.from(jsonDecode(downloadedIdsJson)));
          addLog(
              'Loaded ${_downloadedIds.length} downloaded track IDs from storage');
        } catch (e) {
          addLog('Error loading downloaded IDs: $e');
        }
      }

      final sampleIdsJson = prefs.getString(kSampleIdsKey);
      if (sampleIdsJson != null) {
        try {
          _sampleIds.addAll(Set<String>.from(jsonDecode(sampleIdsJson)));
          addLog('Loaded ${_sampleIds.length} sample track IDs from storage');
        } catch (e) {
          addLog('Error loading sample IDs: $e');
        }
      }

      final oneHourIdsJson = prefs.getString(kOneHourIdsKey);
      if (oneHourIdsJson != null) {
        try {
          _oneHourIds.addAll(Set<String>.from(jsonDecode(oneHourIdsJson)));
          addLog(
              'Loaded ${_oneHourIds.length} one-hour track IDs from storage');
        } catch (e) {
          addLog('Error loading one-hour IDs: $e');
        }
      }

      _buildVisibleTracks();
      addLog('Built visible tracks: ${_visibleTracks.length}');

      // Verify downloads still exist on disk and update if needed
      await _checkDownloads();
      addLog('Verified downloads on disk');

      // Start health check timer to monitor playback
      _startHealthCheckTimer();

      // Request battery optimization exemption for better background playback
      await _requestBatteryOptimizationExemption();

      _isInitialized = true;
      addLog('Initialization complete!');
      notifyListeners();
    } catch (e, stack) {
      addLog('FATAL: Initialization error: $e');
      addLog('Stack: $stack');
      // Mark as initialized anyway to prevent infinite loading
      _isInitialized = true;
      notifyListeners();
    }
  }

  void _startHealthCheckTimer() {
    _healthCheckTimer?.cancel();
    _healthCheckTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      for (var entry in _players.entries) {
        final trackId = entry.key;
        final player = entry.value;

        // Check if player should be playing but isn't
        if (isPlaying(trackId) && !player.playing) {
          addLog(
              'Health check: Detected stopped playback for $trackId - restarting');
          play(trackId);
        }
      }
    });
    addLog('Health check timer started');
  }

  Future<void> _restartPlaybackWithFallback(
      String trackId, AudioPlayer player) async {
    try {
      // First attempt: simple restart
      await player.seek(Duration.zero);
      await player.play();

      // Wait a moment to see if playback starts successfully
      await Future.delayed(const Duration(milliseconds: 500));

      if (!player.playing) {
        // Second attempt: re-set loop mode and restart
        addLog('First restart failed for $trackId - trying loop mode reset');
        await player.setLoopMode(LoopMode.one);
        await player.seek(Duration.zero);
        await player.play();

        await Future.delayed(const Duration(milliseconds: 500));

        if (!player.playing) {
          // Third attempt: full player recreation
          addLog('Second restart failed for $trackId - recreating player');
          await player.dispose();
          _players.remove(trackId);
          await play(trackId);
        }
      }
    } catch (e) {
      addLog('Error in fallback restart for $trackId: $e');
      // As a last resort, try to recreate the player
      try {
        await player.dispose();
        _players.remove(trackId);
        await play(trackId);
      } catch (e2) {
        addLog('Critical error: Could not restart playback for $trackId: $e2');
      }
    }
  }

  Future<void> _requestBatteryOptimizationExemption() async {
    try {
      // Only request on Android
      if (Platform.isAndroid) {
        // Check if we already have the permission
        final status = await Permission.ignoreBatteryOptimizations.status;

        if (!status.isGranted) {
          addLog('Requesting battery optimization exemption...');
          final result = await Permission.ignoreBatteryOptimizations.request();

          if (result.isGranted) {
            addLog('Battery optimization exemption granted');
          } else {
            addLog(
                'Battery optimization exemption denied - playback may be affected by system optimizations');
          }
        } else {
          addLog('Battery optimization exemption already granted');
        }
      }
    } catch (e) {
      addLog('Error requesting battery optimization exemption: $e');
    }
  }

  void _buildVisibleTracks() {
    // Start with static tracks
    final staticTracks = AudioData.allTracks;

    // Merge overrides
    final mergedStatic = staticTracks.map((t) {
      if (_trackOverrides.containsKey(t.id)) {
        // Return override generally, but ensure we keep essential static data if lost (though copyWith is safer)
        final override = _trackOverrides[t.id]!;
        // Ensure static URL/ID aren't tampered if we assume override is full object
        return override;
      }
      return t;
    }).toList();

    // Combine with custom tracks (also check overrides for them?)
    final mergedCustom = _customTracks.map((t) {
      if (_trackOverrides.containsKey(t.id)) return _trackOverrides[t.id]!;
      return t;
    }).toList();

    // Filter out hidden tiles
    final unorderedTracks = [...mergedStatic, ...mergedCustom]
        .where((t) => !_hiddenTiles.contains(t.id))
        .toList();

    // Apply ordering if exists
    if (_tileOrder.isNotEmpty) {
      final Map<String, Track> trackMap = {
        for (var t in unorderedTracks) t.id: t
      };
      _visibleTracks = [];

      // Add tracks in order
      for (var id in _tileOrder) {
        if (trackMap.containsKey(id)) {
          _visibleTracks.add(trackMap[id]!);
          trackMap.remove(id);
        }
      }

      // Add any new tracks not in order (append at end)
      _visibleTracks.addAll(trackMap.values);

      // Update _tileOrder to include new tracks
      if (trackMap.isNotEmpty) {
        _tileOrder.addAll(trackMap.keys);
      }
    } else {
      // Initialize order with current track order
      _visibleTracks = unorderedTracks;
      _tileOrder.addAll(_visibleTracks.map((t) => t.id));
    }

    notifyListeners();
  }

  Future<void> saveHiddenTiles() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kHiddenTilesKey, jsonEncode(_hiddenTiles.toList()));
  }

  Future<void> saveCustomTracks() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_customTracks.map((e) => e.toJson()).toList());
    await prefs.setString(kCustomTracksKey, encoded);
  }

  Future<void> saveOverrides() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded =
        jsonEncode(_trackOverrides.map((k, v) => MapEntry(k, v.toJson())));
    await prefs.setString(kTrackOverridesKey, encoded);
  }

  Future<void> addCustomTrack() async {
    addLog("Picking file...");
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'mp3',
        'wav',
        'aac',
        'm4a',
        'mp4',
        'mov',
        'mkv',
        'webm'
      ],
    );

    if (result != null && result.files.single.path != null) {
      final originalPath = result.files.single.path!;
      final name = result.files.single.name;
      final id = 'custom_${DateTime.now().millisecondsSinceEpoch}';

      // Copy to app dir so it persists safely
      final dir = await getApplicationDocumentsDirectory();
      final ext = name.split('.').last.toLowerCase();
      // final newPath = '${dir.path}/$id.mp3';

      // Conversion removed due to dependency issues on macOS/CocoaPods.
      // Reverting to direct copy. Users should select audio files.

      final targetPath = '${dir.path}/$id.$ext';
      await File(originalPath).copy(targetPath);

      addLog("File imported: $name");

      final newTrack = Track(
        id: id,
        title: name.replaceAll('.$ext', ''),
        description: "Custom Audio",
        duration: "?",
        url: "",
        tags: ["custom", "imported"],
        localFilePath: targetPath,
      );

      _customTracks.add(newTrack);
      await saveCustomTracks();
      _buildVisibleTracks();

      // Auto-tag as downloaded? Not strictly needed for logic but helps consistency
      _downloadedIds.add(id);
    } else {
      addLog("File picker cancelled");
    }
  }

  void updateTrack(String id, {String? title, int? iconCode, int? color}) {
    // Find original
    final existingIndex = _visibleTracks.indexWhere((t) => t.id == id);
    if (existingIndex == -1) return;

    final current = _visibleTracks[existingIndex];
    final updated = current.copyWith(
      title: title,
      customIconCode: iconCode,
      customColor: color,
    );

    // Save to overrides map
    _trackOverrides[id] = updated;
    saveOverrides();
    _buildVisibleTracks();
    addLog("Updated track $id");
  }

  // --- Themes ---
  void setTheme(String theme) {
    _currentTheme = theme;
    SharedPreferences.getInstance().then((p) => p.setString(kThemeKey, theme));
    notifyListeners();
  }

  // --- Audio Control ---
  bool isPlaying(String trackId) =>
      _players.containsKey(trackId) && _players[trackId]!.playing;
  bool isLoading(String trackId) => _loadingTracks.contains(trackId);
  double getVolume(String trackId) => _volumes[trackId] ?? 0.7;

  Future<void> togglePlayback(String trackId) async {
    if (isPlaying(trackId)) {
      await stop(trackId);
    } else {
      await play(trackId);
    }
    _updateWakeLock();
  }

  Future<void> forceRestart(String trackId) async {
    addLog('Force restarting $trackId...');
    // Force stop (ignore errors if strictly needed, but stop() is safe-ish)
    await stop(trackId);
    // Wait a brief moment to ensure cleanup? usually unnecessary with await
    await play(trackId);
  }

  Future<void> play(String trackId) async {
    // If track already has a player, just resume it
    if (_players.containsKey(trackId)) {
      await _players[trackId]!.play();
      notifyListeners();
      return;
    }

    final track = _visibleTracks.firstWhere((t) => t.id == trackId);

    // Set loading state
    _loadingTracks.add(trackId);
    notifyListeners();

    // Create new player for this track
    final player = AudioPlayer();
    _players[trackId] = player;

    try {
      // Set volume BEFORE loading audio source
      await player.setVolume(getVolume(trackId));
      AudioSource? audioSource;
      String? filePath = await _getLocalFilePath(trackId);
      String? samplePath = await _getLocalSamplePath(trackId);
      String? oneHourPath = await _getLocalOneHourPath(trackId);

      if (track.isGenerated) {
        // Handle generated tracks (e.g., Pink Noise)
        // Will be set below with tag
      } else {
        // Priority: Full > 1hr > Sample > Stream

        if (track.localFilePath != null) {
          addLog('Playing CUSTOM local: ${track.localFilePath}');
          filePath = track
              .localFilePath; // Use this as the "downloaded" path essentially
        }

        if (filePath != null &&
            File(filePath).existsSync() &&
            File(filePath).lengthSync() > 0) {
          addLog('Playing FULL local: $filePath');
          // Will be set below
        } else if (oneHourPath != null &&
            File(oneHourPath).existsSync() &&
            File(oneHourPath).lengthSync() > 0) {
          addLog('Playing 1HR local: $oneHourPath');
          // Will be set below
        } else if (samplePath != null &&
            File(samplePath).existsSync() &&
            File(samplePath).lengthSync() > 0) {
          addLog('Playing SAMPLE local: $samplePath');
          // Will be set below
        } else {
          addLog('Streaming: ${track.url}');
          audioSource = AudioSource.uri(Uri.parse(track.url));
        }
      }

      // Set audio source
      if (audioSource != null) {
        await player.setAudioSource(audioSource, preload: true);
      } else {
        // Fallback for file paths if not setting source directly
        String? activePath;
        if (filePath != null &&
            File(filePath).existsSync() &&
            File(filePath).lengthSync() > 0) {
          activePath = filePath;
        } else if (oneHourPath != null &&
            File(oneHourPath).existsSync() &&
            File(oneHourPath).lengthSync() > 0) {
          activePath = oneHourPath;
        } else if (samplePath != null &&
            File(samplePath).existsSync() &&
            File(samplePath).lengthSync() > 0) {
          activePath = samplePath;
        }

        if (activePath != null) {
          await player.setAudioSource(AudioSource.uri(Uri.file(activePath)),
              preload: true);
        } else if (track.isGenerated) {
          // Handle generated tracks using NoiseGenerator
          String type = 'white';
          if (track.id.contains('pink')) {
            type = 'pink';
          } else if (track.id.contains('brown')) {
            type = 'brown';
          }

          addLog('Generating $type noise...');

          final path = await NoiseGenerator.generate(track.id, type);
          await player.setAudioSource(AudioSource.uri(Uri.file(path)),
              preload: true);
        }
      }

      // Set loop mode AFTER loading audio source (critical for reliable looping)
      await player.setLoopMode(LoopMode.one);

      // Set up player state listeners BEFORE starting playback
      player.playingStream.listen(
        (playing) {
          notifyListeners();
        },
        onError: (error) {
          addLog('Playing stream error for $trackId: $error');
        },
      );

      // Listen for when player actually starts playing to clear loading state
      // Also handle unexpected completion (fallback for loop failures)
      player.processingStateStream.listen(
        (state) {
          if (state == ProcessingState.ready && player.playing) {
            // Audio is loaded and playing - clear loading state
            _loadingTracks.remove(trackId);
            notifyListeners();
          } else if (state == ProcessingState.completed) {
            // Audio completed unexpectedly (loop should prevent this)
            // Restart playback as a more robust fallback
            addLog(
                'Audio completed for $trackId - restarting with enhanced fallback');
            _restartPlaybackWithFallback(trackId, player);
          } else if (state == ProcessingState.idle && isPlaying(trackId)) {
            // Player went idle but should still be playing
            addLog('Player went idle for $trackId - restarting');
            _restartPlaybackWithFallback(trackId, player);
          }
        },
        onError: (error) {
          addLog('Processing state error for $trackId: $error');
          _loadingTracks.remove(trackId);
          notifyListeners();
        },
      );

      // Start playback
      await player.play();

      // Fallback: Clear loading state after 5 seconds if not already cleared
      Future.delayed(const Duration(seconds: 5), () {
        if (_loadingTracks.contains(trackId)) {
          addLog('Loading timeout for $trackId - clearing anyway');
          _loadingTracks.remove(trackId);
          notifyListeners();
        }
      });
    } catch (e) {
      addLog('Error playing $trackId: $e');
      // Remove failed player
      _players.remove(trackId);
      _loadingTracks.remove(trackId);
    }

    notifyListeners();
    _updateWakeLock();
  }

  Future<void> stop(String trackId) async {
    if (_players.containsKey(trackId)) {
      addLog('Stopping $trackId');
      await _players[trackId]!.stop();
      await _players[trackId]!.dispose();
      _players.remove(trackId);
      notifyListeners();
      _updateWakeLock();
    }
  }

  Future<void> pause(String trackId) async {
    if (_players.containsKey(trackId)) {
      addLog('Pausing $trackId');
      await _players[trackId]!.pause();
      notifyListeners();
    }
  }

  Future<void> resume(String trackId) async {
    if (_players.containsKey(trackId)) {
      addLog('Resuming $trackId');
      await _players[trackId]!.play();
      notifyListeners();
    }
  }

  void setVolume(String trackId, double volume) {
    _volumes[trackId] = volume;
    if (_players.containsKey(trackId)) {
      _players[trackId]!.setVolume(volume);
    }
    _saveVolumes();
    notifyListeners();
  }

  Future<void> stopAll() async {
    // Save current playing tracks before stopping (for resume functionality)
    _stoppedTrackIds = _players.keys.toList();
    _stoppedVolumes = {for (var id in _stoppedTrackIds) id: getVolume(id)};

    addLog('Stopping ${_stoppedTrackIds.length} tracks: $_stoppedTrackIds');

    // Stop all players and dispose them properly
    final playersList = _players.entries.toList();
    for (var entry in playersList) {
      try {
        addLog('Stopping player: ${entry.key}');
        await entry.value.stop();
        await entry.value.dispose();
      } catch (e) {
        addLog('Error stopping player ${entry.key}: $e');
      }
    }
    _players.clear();
    _loadingTracks.clear();

    addLog('All players stopped. Players remaining: ${_players.length}');
    notifyListeners();
    _updateWakeLock();
  }

  Future<void> resumeStoppedTracks() async {
    if (_stoppedTrackIds.isEmpty) {
      addLog('No stopped tracks to resume');
      return;
    }

    addLog('Resuming ${_stoppedTrackIds.length} tracks: $_stoppedTrackIds');

    // Copy the list since we'll clear it
    final tracksToPlay = List<String>.from(_stoppedTrackIds);
    final volumesToUse = Map<String, double>.from(_stoppedVolumes);

    // Clear stopped tracks
    _stoppedTrackIds = [];
    _stoppedVolumes = {};

    // Start all tracks without awaiting each one
    for (var trackId in tracksToPlay) {
      if (!_visibleTracks.any((t) => t.id == trackId)) {
        addLog('Skipping deleted track: $trackId');
        continue;
      }

      // Set volume before playing
      _volumes[trackId] = volumesToUse[trackId] ?? 0.7;

      // Start playing without awaiting - fire and forget
      play(trackId).catchError((e) {
        addLog('Error playing $trackId: $e');
      });
    }

    notifyListeners();
  }

  // --- Session Management ---
  Future<void> _saveVolumes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kVolumesKey, jsonEncode(_volumes));
  }

  Future<void> _saveSessionState() async {
    if (_players.isEmpty) return; // Don't save empty session

    final playingIds =
        _players.keys.where((id) => _players[id]!.playing).toList();
    if (playingIds.isEmpty)
      return; // Only save if something is actually playing

    final sessionVolumes = Map<String, double>.from(
        {for (var id in playingIds) id: getVolume(id)});

    final session = SessionState(
      playingTrackIds: playingIds,
      volumes: sessionVolumes,
      savedAt: DateTime.now(),
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kLastSessionKey, jsonEncode(session.toJson()));
    addLog('Saved session: ${playingIds.length} tracks');
  }

  Future<void> playLastSession() async {
    if (_lastSession == null) {
      addLog('No last session to restore');
      return;
    }

    addLog(
        'Restoring last session with ${_lastSession!.playingTrackIds.length} tracks');

    // Stop current playback and wait for it to complete
    await stopAll();

    // Clear stopped tracks since we're playing something new
    _stoppedTrackIds = [];
    _stoppedVolumes = {};

    // Add a small delay to ensure players are fully stopped
    await Future.delayed(const Duration(milliseconds: 100));

    // Restore each track with its volume - don't await each one
    for (var trackId in _lastSession!.playingTrackIds) {
      // Check if track still exists
      if (!_visibleTracks.any((t) => t.id == trackId)) {
        addLog('Skipping deleted track: $trackId');
        continue;
      }

      // Set volume before playing
      if (_lastSession!.volumes.containsKey(trackId)) {
        _volumes[trackId] = _lastSession!.volumes[trackId]!;
      }

      // Fire and forget - don't await
      addLog('Starting track: $trackId');
      play(trackId).catchError((e) {
        addLog('Error playing $trackId: $e');
      });
    }

    addLog('Restored last session');
    notifyListeners();
  }

  // --- Tile Reordering ---
  Future<void> reorderTiles(int oldIndex, int newIndex) async {
    if (oldIndex < newIndex) newIndex--;

    final track = _visibleTracks.removeAt(oldIndex);
    _visibleTracks.insert(newIndex, track);

    // Update _tileOrder
    _tileOrder.clear();
    _tileOrder.addAll(_visibleTracks.map((t) => t.id));

    // Persist
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kTileOrderKey, jsonEncode(_tileOrder));

    notifyListeners();
    addLog('Reordered tiles');
  }

  // --- Favorites Management ---
  Future<void> saveFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_favorites.map((f) => f.toJson()).toList());
    await prefs.setString(kFavoritesKey, encoded);
  }

  Future<bool> saveCurrentAsFavorite(String name) async {
    if (_favorites.length >= 5) {
      addLog('Cannot save: Maximum 5 favorites reached');
      return false;
    }

    final playingIds =
        _players.keys.where((id) => _players[id]!.playing).toList();
    if (playingIds.isEmpty) {
      addLog('No tracks playing to save');
      return false;
    }

    final volumes = {for (var id in playingIds) id: getVolume(id)};

    final favorite = FavoritePreset(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      trackIds: playingIds,
      volumes: volumes,
      createdAt: DateTime.now(),
    );

    _favorites.add(favorite);
    await saveFavorites();
    addLog('Saved favorite: $name (${playingIds.length} tracks)');
    notifyListeners();
    return true;
  }

  Future<void> playFavorite(String favoriteId) async {
    final favorite = _favorites.firstWhere((f) => f.id == favoriteId);

    addLog(
        'Playing favorite "${favorite.name}" with ${favorite.trackIds.length} tracks: ${favorite.trackIds}');

    // Stop current playback and wait for it to complete
    await stopAll();

    // Clear stopped tracks since we're playing something new
    _stoppedTrackIds = [];
    _stoppedVolumes = {};

    // Add a small delay to ensure players are fully stopped
    await Future.delayed(const Duration(milliseconds: 100));

    // Play each track with its saved volume - don't await each one
    for (var trackId in favorite.trackIds) {
      if (!_visibleTracks.any((t) => t.id == trackId)) {
        addLog('Skipping deleted track: $trackId');
        continue;
      }

      _volumes[trackId] = favorite.volumes[trackId] ?? 0.7;

      // Fire and forget - don't await
      addLog('Starting favorite track: $trackId');
      play(trackId).catchError((e) {
        addLog('Error playing $trackId: $e');
      });
    }

    // Update last used
    final index = _favorites.indexWhere((f) => f.id == favoriteId);
    _favorites[index] = favorite.copyWith(lastUsed: DateTime.now());
    await saveFavorites();

    addLog('Loaded favorite: ${favorite.name}');
    notifyListeners();
  }

  Future<void> deleteFavorite(String favoriteId) async {
    _favorites.removeWhere((f) => f.id == favoriteId);
    await saveFavorites();
    addLog('Deleted favorite');
    notifyListeners();
  }

  Future<void> renameFavorite(String favoriteId, String newName) async {
    final index = _favorites.indexWhere((f) => f.id == favoriteId);
    if (index != -1) {
      _favorites[index] = _favorites[index].copyWith(name: newName);
      await saveFavorites();
      addLog('Renamed favorite to: $newName');
      notifyListeners();
    }
  }

  Future<bool> overwriteFavorite(String favoriteId) async {
    final playingIds =
        _players.keys.where((id) => _players[id]!.playing).toList();
    if (playingIds.isEmpty) return false;

    final index = _favorites.indexWhere((f) => f.id == favoriteId);
    if (index == -1) return false;

    final volumes = {for (var id in playingIds) id: getVolume(id)};
    final old = _favorites[index];

    _favorites[index] = FavoritePreset(
      id: old.id,
      name: old.name,
      trackIds: playingIds,
      volumes: volumes,
      createdAt: old.createdAt,
      lastUsed: DateTime.now(),
    );

    await saveFavorites();
    addLog('Overwritten favorite: ${old.name}');
    notifyListeners();
    return true;
  }

  // --- Downloads ---
  bool isDownloaded(String trackId) => _downloadedIds.contains(trackId);
  bool isSampleDownloaded(String trackId) => _sampleIds.contains(trackId);
  bool isOneHourDownloaded(String trackId) => _oneHourIds.contains(trackId);
  bool isDownloading(String trackId) => _activeDownloads.contains(trackId);
  double getDownloadProgress(String trackId) =>
      _downloadProgress[trackId] ?? 0.0;

  // Background download callbacks
  void _onDownloadProgress(TaskProgressUpdate update) {
    try {
      final metadata = jsonDecode(update.task.metaData);
      final trackId = metadata['trackId'] as String;

      // Clamp progress to valid range (negative values indicate errors)
      final progress = update.progress.clamp(0.0, 1.0);
      _downloadProgress[trackId] = progress;
      notifyListeners();
    } catch (e) {
      addLog('Error processing download progress: $e');
    }
  }

  void _onDownloadStatus(TaskStatusUpdate update) async {
    try {
      final metadata = jsonDecode(update.task.metaData);
      final trackId = metadata['trackId'] as String;
      final version = metadata['version'] as String;

      switch (update.status) {
        case TaskStatus.complete:
          addLog('Download complete: $trackId ($version)');

          // Update download sets
          switch (version) {
            case 'sample':
              _sampleIds.add(trackId);
              break;
            case '1hr':
              _oneHourIds.add(trackId);
              break;
            case 'full':
              _downloadedIds.add(trackId);
              break;
          }

          _activeDownloads.remove(trackId);
          _downloadProgress.remove(trackId);
          _downloadTasks.remove(trackId);

          // Persist the download IDs immediately
          await _saveDownloadIds();
          addLog('Saved download IDs to storage');

          notifyListeners();
          break;

        case TaskStatus.failed:
          addLog('Download failed: $trackId - ${update.exception}');
          _activeDownloads.remove(trackId);
          _downloadProgress.remove(trackId);
          _downloadTasks.remove(trackId);
          notifyListeners();
          break;

        case TaskStatus.canceled:
          addLog('Download canceled: $trackId');
          _activeDownloads.remove(trackId);
          _downloadProgress.remove(trackId);
          _downloadTasks.remove(trackId);
          notifyListeners();
          break;

        case TaskStatus.paused:
          addLog('Download paused: $trackId');
          notifyListeners();
          break;

        default:
          break;
      }
    } catch (e) {
      addLog('Error processing download status: $e');
    }
  }

  Future<void> _restoreDownloadStates() async {
    try {
      final records = await FileDownloader().database.allRecords();
      addLog('Found ${records.length} download records in database');

      for (var record in records) {
        if (record.task.metaData.isNotEmpty) {
          final metadata = jsonDecode(record.task.metaData);
          final trackId = metadata['trackId'] as String;
          final version = metadata['version'] as String;

          // Only restore truly active downloads (running state)
          // Ignore enqueued, paused, or failed - they need to be restarted fresh
          if (record.status == TaskStatus.running) {
            _activeDownloads.add(trackId);
            // Clamp progress to valid range 0.0-1.0
            _downloadProgress[trackId] = record.progress.clamp(0.0, 1.0);
            _downloadTasks[trackId] = record.task;
            addLog(
                'Restored running download: $trackId ($version) at ${(record.progress * 100).toStringAsFixed(1)}%');
          } else if (record.status == TaskStatus.complete) {
            // Already complete, just make sure it's not in active downloads
            addLog('Found completed download record: $trackId ($version)');
          } else {
            // For paused, enqueued, failed, or other states - cancel and clean up
            addLog(
                'Cleaning up stale download: $trackId ($version) status=${record.status}');
            await _cleanupFailedDownload(trackId, version);
          }
        }
      }

      if (_activeDownloads.isNotEmpty) {
        addLog('Restored ${_activeDownloads.length} active downloads');
        notifyListeners();
      }
    } catch (e) {
      addLog('Error restoring download states: $e');
    }
  }

  Future<void> _cleanupFailedDownload(String trackId, String version) async {
    try {
      // Cancel any existing tasks for this track (both old and new format task IDs)
      // Old format: trackId-version
      // New format: trackId-version-timestamp
      await FileDownloader().cancelTaskWithId('$trackId-$version');

      // Also check database for any tasks matching this trackId and cancel them
      final records = await FileDownloader().database.allRecords();
      for (var record in records) {
        if (record.task.metaData.isNotEmpty) {
          try {
            final metadata = jsonDecode(record.task.metaData);
            if (metadata['trackId'] == trackId &&
                metadata['version'] == version) {
              await FileDownloader().cancelTaskWithId(record.task.taskId);
              await FileDownloader()
                  .database
                  .deleteRecordWithId(record.task.taskId);
              addLog('Canceled and removed stale task: ${record.task.taskId}');
            }
          } catch (_) {}
        }
      }

      // Delete the partial file
      final dir = await getApplicationDocumentsDirectory();
      String fileName;
      switch (version) {
        case 'sample':
          fileName = 'sample_$trackId.mp3';
          break;
        case '1hr':
          fileName = '1hr_$trackId.mp3';
          break;
        default:
          fileName = '$trackId.mp3';
      }

      final file = File('${dir.path}/$fileName');
      if (await file.exists()) {
        final fileSize = await file.length();
        await file.delete();
        addLog(
            'Deleted partial download file: $fileName (was $fileSize bytes)');
      }

      // Clear from our tracking
      _activeDownloads.remove(trackId);
      _downloadProgress.remove(trackId);
      _downloadTasks.remove(trackId);
    } catch (e) {
      addLog('Error cleaning up failed download: $e');
    }
  }

  Future<void> downloadTrack(String trackId, {String version = 'full'}) async {
    if (_activeDownloads.contains(trackId)) {
      addLog('Download already in progress for $trackId');
      return;
    }

    final track = _visibleTracks.firstWhere((t) => t.id == trackId);

    // Skip downloads for generated tracks
    if (track.isGenerated) {
      return;
    }

    addLog('Starting download for: ${track.title} ($version)');

    // Clean up any existing partial download or stale task first
    await _cleanupFailedDownload(trackId, version);

    _activeDownloads.add(trackId);
    _downloadProgress[trackId] = 0.0;
    notifyListeners();

    // Delete other versions first
    await _deleteOtherVersions(trackId, version);

    try {
      String fileName;
      Map<String, String>? headers;

      switch (version) {
        case 'sample':
          fileName = 'sample_$trackId.mp3';
          headers = {'Range': 'bytes=0-${5 * 1024 * 1024}'}; // 5MB for sample
          break;
        case '1hr':
          fileName = '1hr_$trackId.mp3';
          headers = {'Range': 'bytes=0-${60 * 1024 * 1024}'}; // ~60MB for 1hr
          break;
        case 'full':
        default:
          fileName = '$trackId.mp3';
          headers = null; // No limit for full
          break;
      }

      // Create background download task with unique task ID (include timestamp to avoid conflicts)
      final taskId =
          '$trackId-$version-${DateTime.now().millisecondsSinceEpoch}';
      final task = DownloadTask(
        taskId: taskId,
        url: track.url,
        filename: fileName,
        baseDirectory: BaseDirectory.applicationDocuments,
        directory: '', // Empty string means root of baseDirectory
        updates: Updates.statusAndProgress,
        requiresWiFi: false,
        allowPause: false, // Don't allow pause to avoid resume issues
        headers: headers ?? {},
        metaData: jsonEncode({
          'trackId': trackId,
          'version': version,
          'title': track.title,
        }),
        retries: 3,
      );

      _downloadTasks[trackId] = task;

      // Enqueue for background download
      await FileDownloader().enqueue(task);

      addLog('Background download enqueued: ${track.title} (taskId: $taskId)');
    } catch (e) {
      addLog('Download failed: $e');
      _activeDownloads.remove(trackId);
      _downloadProgress.remove(trackId);
      notifyListeners();
    }
  }

  Future<void> cancelDownload(String trackId) async {
    if (_downloadTasks.containsKey(trackId)) {
      await FileDownloader().cancelTaskWithId(_downloadTasks[trackId]!.taskId);
      _downloadTasks.remove(trackId);
      _activeDownloads.remove(trackId);
      _downloadProgress.remove(trackId);
      notifyListeners();
      addLog('Canceled download: $trackId');
    }
  }

  Future<void> deleteDownload(String trackId) async {
    final fullPath = await _getLocalFilePath(trackId);
    if (fullPath != null) {
      final file = File(fullPath);
      if (await file.exists()) await file.delete();
      _downloadedIds.remove(trackId);
    }

    // Also check sample? Usually separate delete action or delete all?
    // For parity, let's just delete full download mostly.

    notifyListeners();
  }

  Future<void> downloadAllSamples() async {
    for (var track in _visibleTracks) {
      if (!track.isGenerated && track.url.isNotEmpty) {
        await downloadTrack(track.id, version: 'sample');
      }
    }
  }

  Future<void> downloadAllOneHour() async {
    for (var track in _visibleTracks) {
      if (!track.isGenerated && track.url.isNotEmpty) {
        await downloadTrack(track.id, version: '1hr');
      }
    }
  }

  Future<void> downloadAllFull() async {
    for (var track in _visibleTracks) {
      if (!track.isGenerated && track.url.isNotEmpty) {
        await downloadTrack(track.id, version: 'full');
      }
    }
  }

  Future<void> _checkDownloads() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      addLog('Checking downloads in: ${dir.path}');

      // Verify persisted download IDs still exist on disk
      // Remove any that no longer exist
      final idsToRemove = <String>[];
      for (var id in _downloadedIds) {
        final path = '${dir.path}/$id.mp3';
        final file = File(path);
        if (!await file.exists() || await file.length() == 0) {
          addLog('Downloaded file missing or empty: $id');
          idsToRemove.add(id);
        }
      }
      for (var id in idsToRemove) {
        _downloadedIds.remove(id);
      }

      final sampleIdsToRemove = <String>[];
      for (var id in _sampleIds) {
        final path = '${dir.path}/sample_$id.mp3';
        final file = File(path);
        if (!await file.exists() || await file.length() == 0) {
          addLog('Sample file missing or empty: $id');
          sampleIdsToRemove.add(id);
        }
      }
      for (var id in sampleIdsToRemove) {
        _sampleIds.remove(id);
      }

      final oneHourIdsToRemove = <String>[];
      for (var id in _oneHourIds) {
        final path = '${dir.path}/1hr_$id.mp3';
        final file = File(path);
        if (!await file.exists() || await file.length() == 0) {
          addLog('1hr file missing or empty: $id');
          oneHourIdsToRemove.add(id);
        }
      }
      for (var id in oneHourIdsToRemove) {
        _oneHourIds.remove(id);
      }

      // Also scan for any files on disk that aren't in our lists (edge case recovery)
      final files = await dir.list().toList();
      for (var f in files) {
        if (f is! File) continue;
        final name = f.uri.pathSegments.last;
        final fileSize = await f.length();
        if (fileSize == 0) continue; // Skip empty files

        if (name.startsWith('sample_') && name.endsWith('.mp3')) {
          final id = name.replaceFirst('sample_', '').replaceFirst('.mp3', '');
          if (!_sampleIds.contains(id)) {
            addLog('Found sample file on disk not in list: $id');
            _sampleIds.add(id);
          }
        } else if (name.startsWith('1hr_') && name.endsWith('.mp3')) {
          final id = name.replaceFirst('1hr_', '').replaceFirst('.mp3', '');
          if (!_oneHourIds.contains(id)) {
            addLog('Found 1hr file on disk not in list: $id');
            _oneHourIds.add(id);
          }
        } else if (name.endsWith('.mp3') && !name.startsWith('custom_')) {
          final id = name.replaceFirst('.mp3', '');
          if (!_downloadedIds.contains(id)) {
            addLog('Found full file on disk not in list: $id');
            _downloadedIds.add(id);
          }
        }
      }

      // Save the verified lists
      await _saveDownloadIds();

      addLog(
          'Downloads verified: ${_downloadedIds.length} full, ${_sampleIds.length} samples, ${_oneHourIds.length} 1hr');
      notifyListeners();
    } catch (e) {
      addLog('Error checking downloads: $e');
      // Continue even if check fails
    }
  }

  Future<void> _saveDownloadIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        kDownloadedIdsKey, jsonEncode(_downloadedIds.toList()));
    await prefs.setString(kSampleIdsKey, jsonEncode(_sampleIds.toList()));
    await prefs.setString(kOneHourIdsKey, jsonEncode(_oneHourIds.toList()));
  }

  Future<String?> _getLocalFilePath(String trackId) async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/$trackId.mp3';
  }

  Future<String?> _getLocalSamplePath(String trackId) async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/sample_$trackId.mp3';
  }

  Future<String?> _getLocalOneHourPath(String trackId) async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/1hr_$trackId.mp3';
  }

  Future<void> _deleteOtherVersions(String trackId, String keepVersion) async {
    final fullPath = await _getLocalFilePath(trackId);
    final samplePath = await _getLocalSamplePath(trackId);
    final oneHourPath = await _getLocalOneHourPath(trackId);

    if (keepVersion != 'full' && fullPath != null) {
      final file = File(fullPath);
      if (await file.exists()) {
        await file.delete();
        _downloadedIds.remove(trackId);
        addLog('Deleted full version of $trackId');
      }
    }

    if (keepVersion != 'sample' && samplePath != null) {
      final file = File(samplePath);
      if (await file.exists()) {
        await file.delete();
        _sampleIds.remove(trackId);
        addLog('Deleted sample version of $trackId');
      }
    }

    if (keepVersion != '1hr' && oneHourPath != null) {
      final file = File(oneHourPath);
      if (await file.exists()) {
        await file.delete();
        _oneHourIds.remove(trackId);
        addLog('Deleted 1hr version of $trackId');
      }
    }
  }

  // --- Sleep Timer ---
  void setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerEnd = null;

    if (minutes > 0) {
      _sleepTimerEnd = DateTime.now().add(Duration(minutes: minutes));
      _sleepTimer = Timer(Duration(minutes: minutes), () {
        stopAll();
        _sleepTimerEnd = null;
        notifyListeners();
      });
      // Start a periodic ticker just to update UI string
      Timer.periodic(const Duration(minutes: 1), (timer) {
        if (_sleepTimerEnd == null) timer.cancel();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  // --- Edit Mode ---
  void toggleEditMode() {
    _editMode = !_editMode;
    notifyListeners();
  }

  Future<void> hideTile(String trackId) async {
    // Check if it is a Custom Track
    final customIndex = _customTracks.indexWhere((t) => t.id == trackId);

    if (customIndex != -1) {
      // It is a custom track: Delete file and remove permanently
      addLog("Deleting custom track: $trackId");
      final track = _customTracks[customIndex];

      // Stop playback if active
      if (isPlaying(trackId)) {
        await stop(trackId);
      }

      // Delete local file
      if (track.localFilePath != null) {
        final file = File(track.localFilePath!);
        if (await file.exists()) {
          await file.delete();
          addLog("Deleted file: ${track.localFilePath}");
        }
      }

      _customTracks.removeAt(customIndex);
      await saveCustomTracks();
    } else {
      // It is a Default Track: Hide and purge data
      addLog("Hiding default track: $trackId");

      // Stop playback
      if (isPlaying(trackId)) {
        await stop(trackId);
      }

      // Add to hidden list
      _hiddenTiles.add(trackId);
      await saveHiddenTiles();

      // Delete downloaded data (Full and Sample)
      await deleteDownload(trackId); // Deletes full
      // Need to delete sample explicitly if generic delete doesn't cover it
      final samplePath = await _getLocalSamplePath(trackId);
      if (samplePath != null) {
        final f = File(samplePath);
        if (await f.exists()) {
          await f.delete();
          _sampleIds.remove(trackId);
        }
      }
    }

    _buildVisibleTracks();
  }

  Future<void> restoreTile(String trackId) async {
    _hiddenTiles.remove(trackId);
    await saveHiddenTiles();
    _buildVisibleTracks();
    addLog("Restored track: $trackId");
  }

  // --- Private Helpers ---
  void _updateWakeLock() {
    bool shouldBeAwake = _players.isNotEmpty || _activeDownloads.isNotEmpty;
    WakelockPlus.toggle(enable: shouldBeAwake);
  }
}
