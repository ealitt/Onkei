class Track {
  final String id;
  final String title;
  final String description;
  final String duration;
  final String url;
  final List<String> tags;
  final bool isGenerated;

  // Customization
  final int? customColor; // ARGB int
  final int? customIconCode; // CodePoint for IconData
  final String? localFilePath; // For uploaded files

  Track({
    required this.id,
    required this.title,
    required this.description,
    required this.duration,
    required this.url,
    required this.tags,
    this.isGenerated = false,
    this.customColor,
    this.customIconCode,
    this.localFilePath,
  });

  Track copyWith({
    String? title,
    int? customColor,
    int? customIconCode,
    String? localFilePath,
  }) {
    return Track(
      id: id,
      title: title ?? this.title,
      description: description,
      duration: duration,
      url: url,
      tags: tags,
      isGenerated: isGenerated,
      customColor: customColor ?? this.customColor,
      customIconCode: customIconCode ?? this.customIconCode,
      localFilePath: localFilePath ?? this.localFilePath,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'duration': duration,
      'url': url,
      'tags': tags,
      'isGenerated': isGenerated,
      'customColor': customColor,
      'customIconCode': customIconCode,
      'localFilePath': localFilePath,
    };
  }

  factory Track.fromJson(Map<String, dynamic> json) {
    return Track(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      duration: json['duration'],
      url: json['url'],
      tags: List<String>.from(json['tags']),
      isGenerated: json['isGenerated'] ?? false,
      customColor: json['customColor'],
      customIconCode: json['customIconCode'],
      localFilePath: json['localFilePath'],
    );
  }
}

class AudioData {
  static final List<Track> allTracks = [
    // Generated
    Track(
      id: "pink_noise_generated",
      title: "Pink Noise",
      description: "Programmatically generated sound",
      duration: "∞",
      url: "", // Generated locally
      tags: ["pink noise", "focus", "sleep", "generated"],
      isGenerated: true,
    ),
    // Nature Sounds
    Track(
      id: "ocean_waves_1",
      title: "Ocean Waves",
      description: "Beach waves - sunset into night",
      duration: "10h",
      url: "https://archive.org/download/relaxingsounds/Waves%201%2010h%20Beach-Sunset%20into%20Night.mp3",
      tags: ["ocean", "waves", "beach", "sleep", "relaxation"],
    ),
    Track(
      id: "heavy_rain_1",
      title: "Heavy Rain",
      description: "Gentle thunder + wind",
      duration: "11h",
      url: "https://archive.org/download/relaxingsounds/Rain%201%20%28Heavy%29%2011h%20GentleThunder%2CWind.mp3",
      tags: ["rain", "thunder", "storm", "sleep", "focus"],
    ),
    Track(
      id: "rainforest_1",
      title: "Rainforest",
      description: "Bubbling river, birds, insects",
      duration: "5h",
      url: "https://archive.org/download/relaxingsounds/Rainforest%205h%20Bubbling%20River%20Falls%28gentle%29%2CBirds%2CInsects%2CAnimals-Daytime%2CSouth%20America.mp3",
      tags: ["rainforest", "river", "birds", "nature", "tropical"],
    ),
    Track(
      id: "thunder_storm_1",
      title: "Thunder Storm",
      description: "Very low rumbling thunder",
      duration: "8h",
      url: "https://archive.org/download/relaxingsounds/Thunder%201%208h%20VeryLowRumbling%2CRain%2CWaves-Beach.mp3",
      tags: ["thunder", "rain", "waves", "storm", "beach"],
    ),
    Track(
      id: "box_fan_1",
      title: "Box Fan",
      description: "Strong box fan white noise",
      duration: "10h",
      url: "https://archive.org/download/relaxingsounds/FAN%201%2010h%20Strong%20Box%20Fan.mp3",
      tags: ["white noise", "fan", "sleep", "focus", "mask noise"],
    ),
    Track(
      id: "campfire_1",
      title: "Campfire",
      description: "Crackling campfire with crickets",
      duration: "10h",
      url: "https://archive.org/download/relaxingsounds/FIRE%201%2010h%20CracklingCampfire%2CCrickets%2CRainOrRiver-Night.mp3",
      tags: ["fire", "campfire", "crackling", "crickets", "night"],
    ),
    Track(
      id: "snowfall_wind_1",
      title: "Snowfall",
      description: "Light wind, dusk into night",
      duration: "10h",
      url: "https://archive.org/download/relaxingsounds/Snowfall%20%26%20Wind%28Lite%29%2010h%20Dusk%20into%20Night-Forest.mp3",
      tags: ["snow", "wind", "forest", "winter", "night"],
    ),
    Track(
      id: "crickets_1",
      title: "Night Crickets",
      description: "River bubbling, owls, night woods",
      duration: "8h",
      url: "https://archive.org/download/relaxingsounds/Crickets%208h%20RiverBubbling%2COwls%2CNightSounds-Woods.mp3",
      tags: ["crickets", "night", "river", "owls", "woods"],
    ),
    Track(
      id: "cosmic_wind_1",
      title: "Cosmic Wind",
      description: "Low-pitch wind / brown noise",
      duration: "8h",
      url: "https://archive.org/download/relaxingsounds/Wind%201%208h%20%28or%20Rapids%29%20Gentle%2CLowPitch%2CBrownNoise.mp3",
      tags: ["wind", "cosmic", "space", "brown noise", "deep", "focus"],
    ),
    // Nature Music
    Track(
      id: "birdsong_meditation_1",
      title: "Birdsong Music",
      description: "Relaxing nature music with birds",
      duration: "8h",
      url: "https://archive.org/download/8HOURSOfRelaxingNatureMusicWithBirdsongMeditationWorkStudySleepRelaxation/8%20HOURS%20of%20Relaxing%20Nature%20Music%20with%20Birdsong%20-%20Meditation%2C%20Work%2C%20Study%2C%20Sleep%2C%20Relaxation.mp3",
      tags: ["music", "birdsong", "meditation"],
    ),
    Track(
      id: "waterfall_hd_1",
      title: "Waterfall Music",
      description: "Music with waterfall sounds",
      duration: "3h",
      url: "https://archive.org/download/8HOURSOfRelaxingNatureMusicWithBirdsongMeditationWorkStudySleepRelaxation/Relaxing%20Music%20with%20Nature%20Sounds%20-%20Waterfall%20HD.mp3",
      tags: ["waterfall", "music", "nature"],
    ),
    Track(
      id: "ocean_relaxation_1",
      title: "Ocean Music",
      description: "Ocean ambient with music",
      duration: "2h",
      url: "https://archive.org/download/8HOURSOfRelaxingNatureMusicWithBirdsongMeditationWorkStudySleepRelaxation/Relaxing%20Ocean.mp3",
      tags: ["ocean", "music", "relaxation"],
    ),
    // Ambient
    Track(
      id: "deep_sleep_music_1",
      title: "Deep Sleep",
      description: "Deep sleep and meditation music",
      duration: "3h",
      url: "https://archive.org/download/8HOURSOfRelaxingNatureMusicWithBirdsongMeditationWorkStudySleepRelaxation/Relaxing%20Sleep%20Music%20Deep%20Sleeping%20Music%2C%20Relaxing%20Music%2C%20Stress%20Relief%2C%20Meditation%20Music%20%E2%98%8568.mp3",
      tags: ["sleep", "meditation", "music"],
    ),
    Track(
      id: "calm_night_1",
      title: "Calm Night",
      description: "Peaceful ambient night sounds",
      duration: "2h",
      url: "https://archive.org/download/8HOURSOfRelaxingNatureMusicWithBirdsongMeditationWorkStudySleepRelaxation/Calm%20Night.mp3",
      tags: ["night", "calm", "ambient"],
    ),
    Track(
      id: "mountain_forest_1",
      title: "Mountain Forest",
      description: "Peaceful forest ambience",
      duration: "1h",
      url: "https://archive.org/download/8HOURSOfRelaxingNatureMusicWithBirdsongMeditationWorkStudySleepRelaxation/Mountain%20Forest.mp3",
      tags: ["forest", "mountain", "nature"],
    ),
    Track(
      id: "thunderstorm_1",
      title: "Thunderstorm",
      description: "Natural thunderstorm",
      duration: "1h",
      url: "https://archive.org/download/8HOURSOfRelaxingNatureMusicWithBirdsongMeditationWorkStudySleepRelaxation/Thunderstorm.mp3",
      tags: ["thunderstorm", "rain", "thunder"],
    ),
    Track(
      id: "warm_campfire_1",
      title: "Warm Fire",
      description: "Crackling campfire sounds",
      duration: "2h",
      url: "https://archive.org/download/8HOURSOfRelaxingNatureMusicWithBirdsongMeditationWorkStudySleepRelaxation/Warm%20Camp%20Fire.mp3",
      tags: ["campfire", "fire", "crackling"],
    ),

    Track(
      id: "brown_noise_1",
      title: "Brown Noise",
      description: "Programmatically generated sound",
      duration: "∞",
      url: "",
      tags: ["brown noise", "deep", "focus", "sleep", "generated"],
      isGenerated: true,
    ),
    Track(
      id: "white_noise_1",
      title: "White Noise",
      description: "Programmatically generated sound",
      duration: "∞",
      url: "",
      tags: ["white noise", "focus", "sleep", "generated"],
      isGenerated: true,
    ),
    // Extended
    Track(
      id: "ultra_soft_noise_1",
      title: "Ultra-Soft Noise",
      description: "60 mins ultra-soft ambient",
      duration: "60min",
      url: "https://freesound.org/people/assett1/sounds/403326/download/403326__assett1__60-minutes-of-ultra-soft-noise-v2.mp3",
      tags: ["ambient", "soft", "noise"],
    ),
  ];
}
