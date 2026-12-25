import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

class NoiseGenerator {
  // Version suffix for cache invalidation when parameters change
  static const String _version = 'v2';

  static Future<String> generate(String trackId, String type) async {
    final dir = await getApplicationDocumentsDirectory();
    // Include version in filename to invalidate old short files
    final file = File('${dir.path}/${trackId}_$_version.wav');

    // If exists, assume good (versioned files are regenerated when version changes)
    if (await file.exists()) return file.path;

    // Clean up old unversioned files
    final oldFile = File('${dir.path}/$trackId.wav');
    if (await oldFile.exists()) {
      await oldFile.delete();
    }

    // Parameters
    const int sampleRate = 44100;
    const int durationSec = 60; // 60 seconds for fewer loop iterations
    const int numSamples = sampleRate * durationSec;
    
    final rng = Random();
    final pcmData = Int16List(numSamples);
    
    if (type == 'pink') {
      _generatePink(pcmData, numSamples, rng);
    } else if (type == 'brown') {
      _generateBrown(pcmData, numSamples, rng);
    } else {
      // White (default)
      _generateWhite(pcmData, numSamples, rng);
    }
    
    // Write WAV file
    final wavBytes = _createWavBuffer(pcmData, sampleRate);
    await file.writeAsBytes(wavBytes);
    
    return file.path;
  }
  
  static void _generateWhite(Int16List pcmData, int numSamples, Random rng) {
    for (int i = 0; i < numSamples; i++) {
      double white = rng.nextDouble() * 2 - 1;
      pcmData[i] = (white * 32767).toInt();
    }
  }

  static void _generatePink(Int16List pcmData, int numSamples, Random rng) {
    // Paul Kellet's refined method
    double b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
    
    for (int i = 0; i < numSamples; i++) {
      final white = rng.nextDouble() * 2 - 1;
      
      b0 = 0.99886 * b0 + white * 0.0555179;
      b1 = 0.99332 * b1 + white * 0.0750759;
      b2 = 0.96900 * b2 + white * 0.1538520;
      b3 = 0.86650 * b3 + white * 0.3104856;
      b4 = 0.55000 * b4 + white * 0.5329522;
      b5 = -0.7616 * b5 - white * 0.0168980;
      
      double pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362;
      pink *= 0.11; // Gain compensation
      b6 = white * 0.115926;
      
      if (pink > 1.0) pink = 1.0;
      if (pink < -1.0) pink = -1.0;
      
      pcmData[i] = (pink * 32767).toInt();
    }
  }

  static void _generateBrown(Int16List pcmData, int numSamples, Random rng) {
    double last = 0;
    for (int i = 0; i < numSamples; i++) {
        double white = rng.nextDouble() * 2 - 1;
        // Integrate
        last = (last + (0.02 * white)) / 1.02; 
        
        // Leaky integrator to keep it centered and stable?
        // Simple Brown noise is just integral of white noise, but needs leak to prevent drift.
        // Or: output = (lastOutput + (0.02 * white)) / 1.02;
        
        last *= 0.99; // Leak
        last += white * 0.1; // Add new randomness
        
        if (last > 1.0) last = 1.0;
        if (last < -1.0) last = -1.0;
        
        pcmData[i] = (last * 32767).toInt();
    }
  }
  
  // Keep legacy for compatibility if needed, but redirection is better
  static Future<String> generatePinkNoise(String trackId) => generate(trackId, 'pink');
  
  static List<int> _createWavBuffer(Int16List pcmData, int sampleRate) {
    const int numChannels = 1;
    final int byteRate = sampleRate * numChannels * 2; // 16-bit = 2 bytes
    const int blockAlign = numChannels * 2;
    const int bitsPerSample = 16;
    
    final int dataSize = pcmData.length * 2;
    final int fileSize = 36 + dataSize;
    
    final header = BytesBuilder();
    
    // RIFF chunk
    header.add('RIFF'.codeUnits);
    header.add(_int32(fileSize));
    header.add('WAVE'.codeUnits);
    
    // fmt chunk
    header.add('fmt '.codeUnits);
    header.add(_int32(16)); // Chunk size
    header.add(_int16(1)); // PCM format
    header.add(_int16(numChannels));
    header.add(_int32(sampleRate));
    header.add(_int32(byteRate));
    header.add(_int16(blockAlign));
    header.add(_int16(bitsPerSample));
    
    // data chunk
    header.add('data'.codeUnits);
    header.add(_int32(dataSize));
    
    // Combine header and data
    final bytes = BytesBuilder();
    bytes.add(header.toBytes());
    bytes.add(pcmData.buffer.asUint8List());
    
    return bytes.toBytes();
  }
  
  static List<int> _int32(int value) {
    final b = Uint8List(4);
    b.buffer.asByteData().setInt32(0, value, Endian.little);
    return b;
  }
  
  static List<int> _int16(int value) {
    final b = Uint8List(2);
    b.buffer.asByteData().setInt16(0, value, Endian.little);
    return b;
  }
}
