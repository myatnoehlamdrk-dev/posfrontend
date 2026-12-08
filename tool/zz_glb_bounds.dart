import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

void main() {
  final bytes = File('phone3d/source/apple_iphone_18_pro_max_black.glb').readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  var offset = 12;
  late Map<String, dynamic> map;
  while (offset + 8 <= bytes.length) {
    final len = data.getUint32(offset, Endian.little);
    final type = data.getUint32(offset + 4, Endian.little);
    final start = offset + 8;
    if (type == 0x4E4F534A) {
      map = jsonDecode(utf8.decode(bytes.sublist(start, start + len))) as Map<String, dynamic>;
      break;
    }
    offset = start + len + ((4 - len % 4) % 4);
  }
  final accessors = (map['accessors'] as List).cast<Map<String, dynamic>>();
  final meshes = (map['meshes'] as List).cast<Map<String, dynamic>>();
  final nodes = (map['nodes'] as List).cast<Map<String, dynamic>>();

  var gMinX = double.infinity, gMinY = double.infinity, gMinZ = double.infinity;
  var gMaxX = -double.infinity, gMaxY = -double.infinity, gMaxZ = -double.infinity;

  for (var ni = 0; ni < nodes.length; ni++) {
    final node = nodes[ni];
    final meshIndex = node['mesh'] as int?;
    if (meshIndex == null) continue;
    final mesh = meshes[meshIndex];
    final prims = (mesh['primitives'] as List).cast<Map<String, dynamic>>();
    for (final prim in prims) {
      final attrs = (prim['attributes'] as Map).cast<String, dynamic>();
      final posIndex = attrs['POSITION'] as int;
      final acc = accessors[posIndex];
      final mn = (acc['min'] as List).cast<num>();
      final mx = (acc['max'] as List).cast<num>();
      gMinX = [gMinX, mn[0].toDouble()].reduce((a,b)=>a<b?a:b);
      gMinY = [gMinY, mn[1].toDouble()].reduce((a,b)=>a<b?a:b);
      gMinZ = [gMinZ, mn[2].toDouble()].reduce((a,b)=>a<b?a:b);
      gMaxX = [gMaxX, mx[0].toDouble()].reduce((a,b)=>a>b?a:b);
      gMaxY = [gMaxY, mx[1].toDouble()].reduce((a,b)=>a>b?a:b);
      gMaxZ = [gMaxZ, mx[2].toDouble()].reduce((a,b)=>a>b?a:b);
      if (node['name'] == 'Front_Screen' || node['name'] == 'Front_Panel' || node['name'] == 'Front_Cam_Glass') {
        stdout.writeln('${node['name']} min=$mn max=$mx');
      }
    }
  }
  stdout.writeln('GLOBAL min=($gMinX, $gMinY, $gMinZ) max=($gMaxX, $gMaxY, $gMaxZ)');
  stdout.writeln('SIZE=(${gMaxX-gMinX}, ${gMaxY-gMinY}, ${gMaxZ-gMinZ})');
  stdout.writeln('CENTER=(${(gMaxX+gMinX)/2}, ${(gMaxY+gMinY)/2}, ${(gMaxZ+gMinZ)/2})');
}
