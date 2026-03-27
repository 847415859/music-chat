import 'dart:ui';

class FamousWork {
  final String title;
  final int year;
  final String description;

  const FamousWork({
    required this.title,
    required this.year,
    required this.description,
  });

  factory FamousWork.fromJson(Map<String, dynamic> json) {
    return FamousWork(
      title: json['title'] as String,
      year: json['year'] as int,
      description: json['description'] as String,
    );
  }
}

class AudioClip {
  final String title;
  final String description;
  final String url;

  const AudioClip({
    required this.title,
    required this.description,
    required this.url,
  });

  factory AudioClip.fromJson(Map<String, dynamic> json) {
    return AudioClip(
      title: json['title'] as String,
      description: json['description'] as String,
      url: json['url'] as String,
    );
  }
}

class VideoItem {
  final String title;
  final String description;
  final String url;

  const VideoItem({
    required this.title,
    required this.description,
    required this.url,
  });

  factory VideoItem.fromJson(Map<String, dynamic> json) {
    return VideoItem(
      title: json['title'] as String,
      description: json['description'] as String,
      url: json['url'] as String,
    );
  }
}

class Musician {
  final String id;
  final String name;
  final String fullName;
  final String era;
  final String born;
  final String birthplace;
  final String died;
  final String nationality;
  final String instrument;
  final Color color;
  final String emoji;
  final String tagline;
  final String personality;
  final String speakingStyle;
  final String greeting;
  final String biographySimple;
  final List<FamousWork> famousWorks;
  final List<String> funFacts;
  final List<String> keywords;
  final List<AudioClip> audioClips;
  final List<VideoItem> videos;
  final String? photo;

  const Musician({
    required this.id,
    required this.name,
    required this.fullName,
    required this.era,
    required this.born,
    required this.birthplace,
    required this.died,
    required this.nationality,
    required this.instrument,
    required this.color,
    required this.emoji,
    required this.tagline,
    required this.personality,
    required this.speakingStyle,
    required this.greeting,
    required this.biographySimple,
    required this.famousWorks,
    required this.funFacts,
    required this.keywords,
    required this.audioClips,
    required this.videos,
    this.photo,
  });

  factory Musician.fromJson(Map<String, dynamic> json) {
    final colorValue = int.parse(json['color'] as String);
    return Musician(
      id: json['id'] as String,
      name: json['name'] as String,
      fullName: json['full_name'] as String,
      era: json['era'] as String,
      born: json['born'] as String,
      birthplace: json['birthplace'] as String,
      died: json['died'] as String,
      nationality: json['nationality'] as String,
      instrument: json['instrument'] as String,
      color: Color(colorValue),
      emoji: json['emoji'] as String,
      tagline: json['tagline'] as String,
      personality: json['personality'] as String,
      speakingStyle: json['speaking_style'] as String,
      greeting: json['greeting'] as String,
      biographySimple: json['biography_simple'] as String,
      famousWorks: (json['famous_works'] as List)
          .map((w) => FamousWork.fromJson(w as Map<String, dynamic>))
          .toList(),
      funFacts: (json['fun_facts'] as List).cast<String>(),
      keywords: (json['keywords'] as List).cast<String>(),
      audioClips: ((json['audio_clips'] as List?) ?? [])
          .map((a) => AudioClip.fromJson(a as Map<String, dynamic>))
          .toList(),
      videos: ((json['videos'] as List?) ?? [])
          .map((v) => VideoItem.fromJson(v as Map<String, dynamic>))
          .toList(),
      photo: json['photo'] as String?,
    );
  }
}
