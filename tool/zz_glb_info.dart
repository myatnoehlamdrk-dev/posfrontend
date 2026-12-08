import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

void main() {
  final bytes = File(
    'phone3d/source/apple_iphone_18_pro_max_black.glb',
  ).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  final magic = utf8.decode(bytes.sublist(0, 4));
  final version = data.getUint32(4, Endian.little);
  final length = data.getUint32(8, Endian.little);
  stdout.writeln('magic=$magic version=$version length=$length bytes=${bytes.length}');

  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final chunkLength = data.getUint32(offset, Endian.little);
    final chunkType = data.getUint32(offset + 4, Endian.little);
    final chunkStart = offset + 8;
    final isJson = chunkType == 0x4E4F534A;
    stdout.writeln(
      'chunk type=0x${chunkType.toRadixString(16)} len=$chunkLength json=$isJson',
    );
    if (isJson) {
      final jsonText = utf8.decode(
        bytes.sublist(chunkStart, chunkStart + chunkLength),
      );
      final map = jsonDecode(jsonText) as Map<String, dynamic>;
      stdout.writeln('asset: ${map['asset']}');
      stdout.writeln('scenes: ${(map['scenes'] as List?)?.length}');
      stdout.writeln('nodes: ${(map['nodes'] as List?)?.length}');
      stdout.writeln('meshes: ${(map['meshes'] as List?)?.length}');
      stdout.writeln('materials: ${(map['materials'] as List?)?.length}');
      stdout.writeln('textures: ${(map['textures'] as List?)?.length}');
      stdout.writeln('images: ${(map['images'] as List?)?.length}');
      stdout.writeln('animations: ${(map['animations'] as List?)?.length}');
      stdout.writeln('extensionsUsed: ${map['extensionsUsed']}');
      stdout.writeln('extensionsRequired: ${map['extensionsRequired']}');

      final nodes = (map['nodes'] as List?) ?? const [];
      stdout.writeln('--- nodes ---');
      for (var i = 0; i < nodes.length; i++) {
        final n = nodes[i] as Map<String, dynamic>;
        stdout.writeln(
          '$i name=${n['name']} mesh=${n['mesh']} children=${n['children']} '
          'translation=${n['translation']} rotation=${n['rotation']} '
          'scale=${n['scale']}',
        );
      }

      final meshes = (map['meshes'] as List?) ?? const [];
      stdout.writeln('--- meshes ---');
      for (var i = 0; i < meshes.length; i++) {
        final m = meshes[i] as Map<String, dynamic>;
        final prims = (m['primitives'] as List?) ?? const [];
        stdout.writeln(
          '$i name=${m['name']} primitives=${prims.length} '
          'materials=${prims.map((p) => (p as Map)['material']).toList()}',
        );
      }

      final mats = (map['materials'] as List?) ?? const [];
      stdout.writeln('--- materials ---');
      for (var i = 0; i < mats.length; i++) {
        final m = mats[i] as Map<String, dynamic>;
        final pbr = m['pbrMetallicRoughness'] as Map<String, dynamic>?;
        stdout.writeln(
          '$i name=${m['name']} baseTexture=${pbr?['baseColorTexture']} '
          'emissive=${m['emissiveFactor']} '
          'emissiveTexture=${m['emissiveTexture']} alphaMode=${m['alphaMode']}',
        );
      }

      final images = (map['images'] as List?) ?? const [];
      stdout.writeln('--- images ---');
      for (var i = 0; i < images.length; i++) {
        final im = images[i] as Map<String, dynamic>;
        stdout.writeln(
          '$i name=${im['name']} uri=${im['uri']} mime=${im['mimeType']} '
          'bufferView=${im['bufferView']}',
        );
      }

      final animations = (map['animations'] as List?) ?? const [];
      stdout.writeln('--- animations ---');
      for (var i = 0; i < animations.length; i++) {
        final a = animations[i] as Map<String, dynamic>;
        stdout.writeln(
          '$i name=${a['name']} channels=${(a['channels'] as List?)?.length}',
        );
      }
      break;
    }
    offset = chunkStart + chunkLength + ((4 - chunkLength % 4) % 4);
  }
}
