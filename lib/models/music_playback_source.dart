class MusicPlaybackSource {
  const MusicPlaybackSource({
    required this.id,
    required this.quality,
    required this.format,
    required this.musUrl,
    this.size = '0',
    this.duration = 0,
    this.bitrate,
    this.sampleRate,
    this.bitDepth,
    this.channels,
    this.codec,
  });

  final String id;
  final String quality;
  final String format;
  final String musUrl;
  final String size;
  final double duration;
  final num? bitrate;
  final num? sampleRate;
  final num? bitDepth;
  final num? channels;
  final String? codec;

  static num? _number(Object? value) =>
      value is num ? value : num.tryParse(value?.toString() ?? '');

  factory MusicPlaybackSource.fromJson(Map<String, dynamic> json) =>
      MusicPlaybackSource(
        id: json['id'].toString(),
        quality: json['quality']?.toString() ?? 'high',
        format: json['format']?.toString() ?? '',
        musUrl: json['musUrl']?.toString() ?? '',
        size: json['size']?.toString() ?? '0',
        duration: _number(json['duration'])?.toDouble() ?? 0,
        bitrate: _number(json['bitrate']),
        sampleRate: _number(json['sampleRate']),
        bitDepth: _number(json['bitDepth']),
        channels: _number(json['channels']),
        codec: json['codec']?.toString(),
      );

  String get label => switch (quality) {
        'low' => '流畅',
        'standard' => '标准',
        'high' => '高品质',
        'lossless' => '无损',
        'hires' => '高解析度无损',
        _ => quality,
      };

  String? get sizeLabel {
    final bytes = num.tryParse(size);
    if (bytes == null || bytes <= 0) return null;
    return bytes >= 1024 * 1024
        ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  List<String> get audioSpecs => [
        if (bitrate != null && bitrate! > 0) '${_format(bitrate! / 1000)} kbps',
        if (sampleRate != null && sampleRate! > 0)
          '${_format(sampleRate! / 1000)} kHz',
        if (bitDepth != null && bitDepth! > 0) '$bitDepth bit',
        if (channels != null && channels! > 0) '$channels 声道',
      ];

  String get description => [
        if (format.isNotEmpty) format.toUpperCase(),
        if (codec?.isNotEmpty == true &&
            codec!.toLowerCase() != format.toLowerCase())
          codec!.toUpperCase(),
        ...audioSpecs,
        if (sizeLabel case final size?) size,
      ].join(' · ');

  static String _format(num value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}
