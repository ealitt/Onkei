import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import 'models.dart';
import 'utils/noise_generator.dart';

const String kThemeKey = 'theme_key';
const String kVolumesKey = 'volumes_key';
const String kHiddenTilesKey = 'hidden_tiles_key';
const String kTileOrderKey = 'tile_order_key';
const String kCustomTracksKey = 'custom_tracks_key';
const String kTrackOverridesKey = 'track_overrides_key'; // For customized icons/colors
const String kShowSourceBadgesKey = 'show_source_badges_key';

class AppState extends ChangeNotifier {
  // Theme
  String _currentTheme = 'earth';
  String get currentTheme => _currentTheme;
  
  // Tracks
  List<Track> _visibleTracks = [];
  List<Track> get visibleTracks => _visibleTracks;
  List<Track> _customTracks = [];
  Map<String, Track> _trackOverrides = {}; // id -> mutated track copy

  // Audio Players (only active ones)
  final Map<String, AudioPlayer> _players = {};
  final Map<String, double> _volumes = {};
  
  // Downloads
  final Set<String> _activeDownloads = {};
  final Map<String, double> _downloadProgress = {}; // 0.0 to 1.0
  final Set<String> _downloadedIds = {}; // Track IDs (full)
  final Set<String> _sampleIds = {}; // Track IDs (sample)

  // Edit Mode
  bool _editMode = false;
  bool get editMode => _editMode;
  List<String> _tileOrder = [];
  List<String> get tileOrder => _tileOrder;
  Set<String> _hiddenTiles = {};
  Set<String> get hiddenTiles => _hiddenTiles;

  
  // Sleep Timer
  Timer? _sleepTimer;
  DateTime? _sleepTimerEnd;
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
    notifyListeners();
  }
  
  void toggleSourceBadges(bool value) {
    _showSourceBadges = value;
    SharedPreferences.getInstance().then((p) => p.setBool(kShowSourceBadgesKey, value));
    notifyListeners();
  }

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  // Init
  AppState() {
    _init();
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
      
      // Load persisted state
      final prefs = await SharedPreferences.getInstance();
      _currentTheme = prefs.getString(kThemeKey) ?? 'earth';
      _showSourceBadges = prefs.getBool(kShowSourceBadgesKey) ?? false;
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
          _trackOverrides = decoded.map((key, value) => MapEntry(key, Track.fromJson(value)));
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

      _buildVisibleTracks();
      addLog('Built visible tracks: ${_visibleTracks.length}');

      // Check downloads - this is async and won't block
      await _checkDownloads();
      addLog('Checked downloads');
      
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
    
    _visibleTracks = [...mergedStatic, ...mergedCustom]
        .where((t) => !_hiddenTiles.contains(t.id))
        .toList();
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
     final encoded = jsonEncode(_trackOverrides.map((k, v) => MapEntry(k, v.toJson())));
     await prefs.setString(kTrackOverridesKey, encoded);
  }
  
  Future<void> addCustomTrack() async {
    addLog("Picking file...");
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3', 'wav', 'aac', 'm4a', 'mp4', 'mov', 'mkv', 'webm'],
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
  bool isPlaying(String trackId) => _players.containsKey(trackId) && _players[trackId]!.playing;
  bool isLoading(String trackId) => _activeDownloads.contains(trackId); // simplified loading status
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
    // Stop if exists (restart logic)
    if (_players.containsKey(trackId)) {
      _players[trackId]!.play();
      notifyListeners();
      return;
    }

    final track = _visibleTracks.firstWhere((t) => t.id == trackId);

    
    final player = AudioPlayer();
    _players[trackId] = player;
    
    try {
      AudioSource? audioSource;
      String? filePath = await _getLocalFilePath(trackId);
      String? samplePath = await _getLocalSamplePath(trackId);

      if (track.isGenerated) {
        // Handle generated tracks (e.g., Pink Noise)
        // Will be set below with tag
      } else {
        // Priority: Full > Sample > Stream
        
        if (track.localFilePath != null) {
           addLog('Playing CUSTOM local: ${track.localFilePath}');
           filePath = track.localFilePath; // Use this as the "downloaded" path essentially
        }

        if (filePath != null && File(filePath).existsSync() && File(filePath).lengthSync() > 0) {
          addLog('Playing FULL local: $filePath');
          // Will be set below
        } else if (samplePath != null && File(samplePath).existsSync() && File(samplePath).lengthSync() > 0) {
          addLog('Playing SAMPLE local: $samplePath');
          // Will be set below
        } else {
          addLog('Streaming: ${track.url}');
          audioSource = AudioSource.uri(
            Uri.parse(track.url), 
            tag: MediaItem(
              id: trackId,
              title: track.title,
              artist: "Background Noise",
              artUri: null, // Could add app icon or specific art if available
            ),
          );
        }
      }

      await player.setVolume(getVolume(trackId));
      await player.setLoopMode(LoopMode.one); // Loop forever
      
      if (audioSource != null) {
         await player.setAudioSource(audioSource);
      } else {
        // Fallback for file paths if not setting source directly
        // But with just_audio_background, we should wrap files too
        String? activePath;
        if (filePath != null && File(filePath).existsSync() && File(filePath).lengthSync() > 0) activePath = filePath;
        else if (samplePath != null && File(samplePath).existsSync() && File(samplePath).lengthSync() > 0) activePath = samplePath;
        
        if (activePath != null) {
           await player.setAudioSource(AudioSource.uri(
             Uri.file(activePath),
             tag: MediaItem(
              id: trackId,
               title: track.title,
               artist: "Background Noise",
               artUri: null,
             )
           ));
        } else if (track.isGenerated) {
           // Handled generated tracks using NoiseGenerator using specific logic if ID matches specific types
           String type = 'white';
           if (track.id.contains('pink')) type = 'pink';
           else if (track.id.contains('brown')) type = 'brown';
           
           addLog('Generating $type noise...');
           
           final path = await NoiseGenerator.generate(track.id, type);
           await player.setAudioSource(AudioSource.uri(
             Uri.file(path),
             tag: MediaItem(
               id: trackId,
               title: track.title,
               artist: "Generated Noise",
             ),
           ));
        }
      }

      player.play();
    } catch (e) {
      addLog('Error playing $trackId: $e');
      _players.remove(trackId);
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

  void setVolume(String trackId, double volume) {
    _volumes[trackId] = volume;
    if (_players.containsKey(trackId)) {
      _players[trackId]!.setVolume(volume);
    }
    notifyListeners();
  }
  
  void stopAll() {
    for (var p in _players.values) {
      p.stop();
      p.dispose();
    }
    _players.clear();
    notifyListeners();
    _updateWakeLock();
  }

  // --- Downloads ---
  bool isDownloaded(String trackId) => _downloadedIds.contains(trackId);
  bool isSampleDownloaded(String trackId) => _sampleIds.contains(trackId);
  bool isDownloading(String trackId) => _activeDownloads.contains(trackId);
  double getDownloadProgress(String trackId) => _downloadProgress[trackId] ?? 0.0;

  Future<void> downloadTrack(String trackId, {bool isSample = false}) async {
    if (_activeDownloads.contains(trackId)) return;

    final track = _visibleTracks.firstWhere((t) => t.id == trackId);
    
    // Skip downloads for generated tracks
    if (track.isGenerated) {
      // Mark as "downloaded" so UI shows success if needed, though usually they are just available
      return;
    }

    _activeDownloads.add(trackId);
    _downloadProgress[trackId] = 0.0;
    notifyListeners();
    _updateWakeLock(); // Keep screen on during download

    addLog('Downloading ${track.title}...');
    try {
      final dir = await getApplicationDocumentsDirectory();
      final fileName = isSample ? 'sample_$trackId.mp3' : '$trackId.mp3';
      final savePath = '${dir.path}/$fileName';

      // Dio download
      final dio = Dio();
      final Options options = isSample ? Options(headers: {'Range': 'bytes=0-${5*1024*1024}'}) : Options();
      
      await dio.download(
        track.url, 
        savePath,
        options: options,
        onReceiveProgress: (received, total) {
          if (total != -1) {
             _downloadProgress[trackId] = received / total;
             // Capping sample progress visually if needed, but simple usually works
             notifyListeners();
          }
        },
      );

      // Verify
      final file = File(savePath);
      if (await file.exists() && await file.length() > 0) {
        addLog('Download complete: $trackId');
        if (isSample) {
          _sampleIds.add(trackId);
        } else {
          _downloadedIds.add(trackId);
        }
      } else {
        addLog('Download failed (empty file): $trackId');
      }
    } catch (e) {
      addLog('Download failed: $e');
      // Show toast logic handled in UI listening to state or via scaffold messenger
    } finally {
      _activeDownloads.remove(trackId);
      _downloadProgress.remove(trackId);
      notifyListeners();
      _updateWakeLock();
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

  Future<void> _checkDownloads() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final files = await dir.list().toList(); // Use async list() instead of listSync()
      
      for (var f in files) {
        final name = f.uri.pathSegments.last;
        if (name.startsWith('sample_')) {
          final id = name.replaceFirst('sample_', '').replaceFirst('.mp3', '');
          _sampleIds.add(id);
        } else if (name.endsWith('.mp3')) {
          final id = name.replaceFirst('.mp3', '');
          _downloadedIds.add(id);
        }
      }
      notifyListeners();
    } catch (e) {
      addLog('Error checking downloads: $e');
      // Continue even if check fails
    }
  }

  Future<String?> _getLocalFilePath(String trackId) async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/$trackId.mp3';
  }
  
  Future<String?> _getLocalSamplePath(String trackId) async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/sample_$trackId.mp3';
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
