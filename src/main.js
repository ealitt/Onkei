import * as Tone from 'tone';
import audioLibraryData from './assets/data/audioLibrary.json';

// State Management
const AppState = {
  tracks: new Map(),
  activePlayers: new Map(),
  tileOrder: [],
  hiddenTiles: new Set(),
  editMode: false,
  isFirstRun: true,
  pinkNoisePlayer: null,
  dragState: null
};

// Icon mapping for different track types
const TRACK_ICONS = {
  ocean: '🌊',
  rain: '🌧️',
  thunder: '⛈️',
  rainforest: '🌴',
  fire: '🔥',
  campfire: '🔥',
  snow: '❄️',
  crickets: '🦗',
  wind: '💨',
  cosmic: '🌌',
  music: '🎵',
  waterfall: '💧',
  sleep: '😴',
  meditation: '🧘',
  night: '🌙',
  forest: '🌲',
  mountain: '⛰️',
  ambient: '✨',
  'pink noise': '🎀',
  'brown noise': '🟤',
  'white noise': '⚪',
  default: '🎧'
};

// Storage Manager
class StorageManager {
  constructor() {
    this.STORAGE_KEY = 'backgroundNoisePlayer';
  }

  async load() {
    try {
      const stored = localStorage.getItem(this.STORAGE_KEY);
      return stored ? JSON.parse(stored) : null;
    } catch (error) {
      console.error('Failed to load storage:', error);
      return null;
    }
  }

  async save(data) {
    try {
      localStorage.setItem(this.STORAGE_KEY, JSON.stringify(data));
    } catch (error) {
      console.error('Failed to save storage:', error);
    }
  }

  async getState() {
    const data = await this.load();
    return {
      tileOrder: data?.tileOrder || [],
      hiddenTiles: new Set(data?.hiddenTiles || []),
      volumes: data?.volumes || {},
      isFirstRun: data?.isFirstRun ?? true
    };
  }

  async saveState(state) {
    await this.save({
      tileOrder: state.tileOrder,
      hiddenTiles: Array.from(state.hiddenTiles),
      volumes: state.volumes,
      isFirstRun: false
    });
  }
}

const storage = new StorageManager();

// Pink Noise Generator using Tone.js
class PinkNoiseGenerator {
  constructor() {
    this.noise = null;
    this.filter = null;
    this.volume = null;
    this.isPlaying = false;
  }

  async init() {
    await Tone.start();

    // Create pink noise using filtered noise
    this.noise = new Tone.Noise('pink');
    this.volume = new Tone.Volume(0);
    this.filter = new Tone.Filter({
      type: 'lowpass',
      frequency: 8000,
      rolloff: -12
    });

    this.noise.chain(this.filter, this.volume, Tone.Destination);
  }

  async play() {
    if (!this.noise) await this.init();
    this.noise.start();
    this.isPlaying = true;
  }

  stop() {
    if (this.noise) {
      this.noise.stop();
      this.isPlaying = false;
    }
  }

  setVolume(value) {
    if (this.volume) {
      // Convert 0-100 to decibels (-60 to 0)
      const db = value === 0 ? -Infinity : (value / 100) * 60 - 60;
      this.volume.volume.value = db;
    }
  }

  dispose() {
    this.stop();
    if (this.noise) this.noise.dispose();
    if (this.filter) this.filter.dispose();
    if (this.volume) this.volume.dispose();
  }
}

// Audio Player Manager
class AudioPlayerManager {
  constructor() {
    this.players = new Map();
  }

  createPlayer(trackId, url) {
    const audio = new Audio();
    audio.crossOrigin = 'anonymous';
    audio.loop = true;
    audio.preload = 'none';
    audio.src = url;

    const player = {
      audio,
      volume: 70,
      isLoading: false,
      error: null
    };

    this.players.set(trackId, player);
    return player;
  }

  async play(trackId) {
    const player = this.players.get(trackId);
    if (!player) return false;

    try {
      player.isLoading = true;
      player.error = null;

      // Set volume before playing
      player.audio.volume = player.volume / 100;

      await player.audio.play();
      player.isLoading = false;
      return true;
    } catch (error) {
      console.error(`Failed to play track ${trackId}:`, error);
      player.error = error.message;
      player.isLoading = false;
      return false;
    }
  }

  stop(trackId) {
    const player = this.players.get(trackId);
    if (player && player.audio) {
      player.audio.pause();
      player.audio.currentTime = 0;
    }
  }

  setVolume(trackId, volume) {
    const player = this.players.get(trackId);
    if (player) {
      player.volume = volume;
      player.audio.volume = volume / 100;
    }
  }

  isPlaying(trackId) {
    const player = this.players.get(trackId);
    return player && !player.audio.paused;
  }

  stopAll() {
    this.players.forEach((player, trackId) => {
      this.stop(trackId);
    });
  }

  dispose(trackId) {
    const player = this.players.get(trackId);
    if (player) {
      player.audio.pause();
      player.audio.src = '';
      this.players.delete(trackId);
    }
  }
}

const audioManager = new AudioPlayerManager();

// Get icon for track based on tags
function getTrackIcon(track) {
  if (track.id === 'pink_noise_generated') return TRACK_ICONS['pink noise'];

  const tags = track.tags || [];
  for (const tag of tags) {
    if (TRACK_ICONS[tag]) return TRACK_ICONS[tag];
  }

  return TRACK_ICONS.default;
}

// Create tile element
function createTileElement(track) {
  const tile = document.createElement('div');
  tile.className = 'audio-tile';
  tile.dataset.id = track.id;

  const isHidden = AppState.hiddenTiles.has(track.id);
  if (isHidden) {
    tile.classList.add('hidden');
  }

  const icon = getTrackIcon(track);

  tile.innerHTML = `
    <div class="tile-content">
      <div class="tile-icon">${icon}</div>
      <div class="tile-title">${track.title}</div>
      <div class="tile-description">${track.description || ''}</div>
      ${track.duration ? `<div class="tile-duration">${track.duration}</div>` : ''}
    </div>
    <div class="volume-control">
      <input type="range" class="volume-slider" min="0" max="100" value="70">
      <div class="volume-label">
        <span>Volume</span>
        <span class="volume-value">70%</span>
      </div>
    </div>
    <button class="hide-btn" title="Hide tile">×</button>
  `;

  // Click to play/stop
  tile.addEventListener('click', (e) => {
    if (AppState.editMode) return;
    if (e.target.classList.contains('volume-slider')) return;
    if (e.target.classList.contains('hide-btn')) return;

    togglePlayback(track.id);
  });

  // Volume control
  const volumeSlider = tile.querySelector('.volume-slider');
  const volumeValue = tile.querySelector('.volume-value');

  volumeSlider.addEventListener('input', (e) => {
    e.stopPropagation();
    const volume = parseInt(e.target.value);
    volumeValue.textContent = `${volume}%`;

    if (track.id === 'pink_noise_generated') {
      if (AppState.pinkNoisePlayer) {
        AppState.pinkNoisePlayer.setVolume(volume);
      }
    } else {
      audioManager.setVolume(track.id, volume);
    }
  });

  // Hide button
  const hideBtn = tile.querySelector('.hide-btn');
  hideBtn.addEventListener('click', (e) => {
    e.stopPropagation();
    hideTile(track.id);
  });

  // Long press for drag (edit mode)
  let longPressTimer;
  tile.addEventListener('touchstart', (e) => {
    if (AppState.editMode) return;

    longPressTimer = setTimeout(() => {
      enterEditMode();
    }, 800);
  });

  tile.addEventListener('touchend', () => {
    clearTimeout(longPressTimer);
  });

  tile.addEventListener('touchmove', () => {
    clearTimeout(longPressTimer);
  });

  return tile;
}

// Toggle playback
async function togglePlayback(trackId) {
  const tile = document.querySelector(`[data-id="${trackId}"]`);
  if (!tile) return;

  const isPlaying = tile.classList.contains('playing');

  if (isPlaying) {
    // Stop playback
    if (trackId === 'pink_noise_generated') {
      if (AppState.pinkNoisePlayer) {
        AppState.pinkNoisePlayer.stop();
      }
    } else {
      audioManager.stop(trackId);
    }
    tile.classList.remove('playing');
  } else {
    // Start playback
    tile.classList.add('playing');

    if (trackId === 'pink_noise_generated') {
      if (!AppState.pinkNoisePlayer) {
        AppState.pinkNoisePlayer = new PinkNoiseGenerator();
      }
      await AppState.pinkNoisePlayer.play();

      // Set initial volume
      const volumeSlider = tile.querySelector('.volume-slider');
      AppState.pinkNoisePlayer.setVolume(parseInt(volumeSlider.value));
    } else {
      const track = AppState.tracks.get(trackId);
      if (!track) return;

      let player = audioManager.players.get(trackId);
      if (!player) {
        player = audioManager.createPlayer(trackId, track.url);
      }

      const success = await audioManager.play(trackId);
      if (!success) {
        tile.classList.remove('playing');
        alert('Failed to play audio. Please check your connection.');
      }
    }
  }
}

// Stop all playback
function stopAllPlayback() {
  audioManager.stopAll();
  if (AppState.pinkNoisePlayer) {
    AppState.pinkNoisePlayer.stop();
  }

  document.querySelectorAll('.audio-tile.playing').forEach(tile => {
    tile.classList.remove('playing');
  });
}

// Hide tile
function hideTile(trackId) {
  AppState.hiddenTiles.add(trackId);
  const tile = document.querySelector(`[data-id="${trackId}"]`);
  if (tile) {
    tile.classList.add('hidden');
  }
  saveState();
}

// Show all hidden tiles
function showAllTiles() {
  AppState.hiddenTiles.clear();
  document.querySelectorAll('.audio-tile.hidden').forEach(tile => {
    tile.classList.remove('hidden');
  });
  saveState();
}

// Edit mode
function enterEditMode() {
  AppState.editMode = true;
  document.body.classList.add('edit-mode');
  document.getElementById('editModeBtn').classList.add('active');

  // Add wiggle animation
  document.querySelectorAll('.audio-tile').forEach(tile => {
    tile.classList.add('wiggle');
  });
}

function exitEditMode() {
  AppState.editMode = false;
  document.body.classList.remove('edit-mode');
  document.getElementById('editModeBtn').classList.remove('active');

  // Remove wiggle animation
  document.querySelectorAll('.audio-tile').forEach(tile => {
    tile.classList.remove('wiggle');
  });
}

function toggleEditMode() {
  if (AppState.editMode) {
    exitEditMode();
  } else {
    enterEditMode();
  }
}

// Drag and drop reordering
function setupDragAndDrop() {
  const container = document.getElementById('tileContainer');
  let draggedElement = null;
  let touchStartPos = { x: 0, y: 0 };

  container.addEventListener('touchstart', (e) => {
    if (!AppState.editMode) return;

    const tile = e.target.closest('.audio-tile');
    if (!tile) return;

    draggedElement = tile;
    touchStartPos = {
      x: e.touches[0].clientX,
      y: e.touches[0].clientY
    };
  }, { passive: true });

  container.addEventListener('touchmove', (e) => {
    if (!AppState.editMode || !draggedElement) return;

    const touch = e.touches[0];
    const elementBelow = document.elementFromPoint(touch.clientX, touch.clientY);
    const droppableBelow = elementBelow?.closest('.audio-tile');

    if (droppableBelow && droppableBelow !== draggedElement) {
      // Swap elements
      const allTiles = [...container.querySelectorAll('.audio-tile')];
      const draggedIndex = allTiles.indexOf(draggedElement);
      const targetIndex = allTiles.indexOf(droppableBelow);

      if (draggedIndex < targetIndex) {
        droppableBelow.after(draggedElement);
      } else {
        droppableBelow.before(draggedElement);
      }

      updateTileOrder();
    }
  }, { passive: true });

  container.addEventListener('touchend', () => {
    draggedElement = null;
  }, { passive: true });
}

function updateTileOrder() {
  const tiles = document.querySelectorAll('.audio-tile');
  AppState.tileOrder = Array.from(tiles).map(tile => tile.dataset.id);
  saveState();
}

// Render tiles
function renderTiles() {
  const container = document.getElementById('tileContainer');
  container.innerHTML = '';

  const tracks = Array.from(AppState.tracks.values());

  // Sort by stored order if available
  if (AppState.tileOrder.length > 0) {
    tracks.sort((a, b) => {
      const aIndex = AppState.tileOrder.indexOf(a.id);
      const bIndex = AppState.tileOrder.indexOf(b.id);
      if (aIndex === -1) return 1;
      if (bIndex === -1) return -1;
      return aIndex - bIndex;
    });
  }

  tracks.forEach(track => {
    const tile = createTileElement(track);
    container.appendChild(tile);
  });

  // Update tile order
  AppState.tileOrder = tracks.map(t => t.id);
}

// Load audio library
async function loadAudioLibrary() {
  try {
    const library = audioLibraryData.audioLibrary;

    // Add pink noise tile first
    const pinkNoiseTile = {
      id: 'pink_noise_generated',
      title: 'Pink Noise',
      description: 'Generated pink noise - scientifically proven for focus and sleep',
      duration: '∞',
      tags: ['pink noise', 'focus', 'sleep'],
      isGenerated: true
    };
    AppState.tracks.set(pinkNoiseTile.id, pinkNoiseTile);

    // Add all tracks from library
    library.categories.forEach(category => {
      category.tracks.forEach(track => {
        AppState.tracks.set(track.id, track);
      });
    });

    return true;
  } catch (error) {
    console.error('Failed to load audio library:', error);
    return false;
  }
}

// Save state
async function saveState() {
  const volumes = {};
  AppState.tracks.forEach((track, trackId) => {
    const tile = document.querySelector(`[data-id="${trackId}"]`);
    if (tile) {
      const volumeSlider = tile.querySelector('.volume-slider');
      if (volumeSlider) {
        volumes[trackId] = parseInt(volumeSlider.value);
      }
    }
  });

  await storage.saveState({
    tileOrder: AppState.tileOrder,
    hiddenTiles: AppState.hiddenTiles,
    volumes
  });
}

// Initialize app
async function initApp() {
  const loadingOverlay = document.getElementById('loadingOverlay');

  try {
    // Load audio library
    await loadAudioLibrary();

    // Load saved state
    const savedState = await storage.getState();
    AppState.tileOrder = savedState.tileOrder;
    AppState.hiddenTiles = savedState.hiddenTiles;
    AppState.isFirstRun = savedState.isFirstRun;

    // Render tiles
    renderTiles();

    // Restore volumes
    if (savedState.volumes) {
      Object.entries(savedState.volumes).forEach(([trackId, volume]) => {
        const tile = document.querySelector(`[data-id="${trackId}"]`);
        if (tile) {
          const volumeSlider = tile.querySelector('.volume-slider');
          const volumeValue = tile.querySelector('.volume-value');
          if (volumeSlider && volumeValue) {
            volumeSlider.value = volume;
            volumeValue.textContent = `${volume}%`;
          }
        }
      });
    }

    // Setup drag and drop
    setupDragAndDrop();

    // Setup controls
    document.getElementById('stopAllBtn').addEventListener('click', stopAllPlayback);
    document.getElementById('editModeBtn').addEventListener('click', toggleEditMode);

    // Save first run completion
    if (AppState.isFirstRun) {
      await saveState();
    }

    // Hide loading overlay
    setTimeout(() => {
      loadingOverlay.classList.add('hidden');
    }, 500);

  } catch (error) {
    console.error('Failed to initialize app:', error);
    loadingOverlay.innerHTML = `
      <div style="color: #e94560;">
        <p>Failed to load application</p>
        <p style="font-size: 0.8rem;">${error.message}</p>
      </div>
    `;
  }
}

// Prevent screen from sleeping when audio is playing
function setupWakeLock() {
  if ('wakeLock' in navigator) {
    let wakeLock = null;

    const requestWakeLock = async () => {
      try {
        wakeLock = await navigator.wakeLock.request('screen');
      } catch (err) {
        console.error('Wake Lock error:', err);
      }
    };

    // Request wake lock when audio starts playing
    const observer = new MutationObserver(() => {
      const hasPlaying = document.querySelector('.audio-tile.playing');
      if (hasPlaying && !wakeLock) {
        requestWakeLock();
      } else if (!hasPlaying && wakeLock) {
        wakeLock.release();
        wakeLock = null;
      }
    });

    observer.observe(document.getElementById('tileContainer'), {
      attributes: true,
      subtree: true,
      attributeFilter: ['class']
    });
  }
}

// Initialize on DOM ready
if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', () => {
    initApp();
    setupWakeLock();
  });
} else {
  initApp();
  setupWakeLock();
}
