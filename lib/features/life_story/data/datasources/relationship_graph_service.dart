import 'dart:math';
import 'package:flutter/material.dart';
import '../models/relationship_node_model.dart';
import '../models/memory_model.dart';

class RelationshipGraphService {
  static final RelationshipGraphService _instance =
      RelationshipGraphService._internal();
  factory RelationshipGraphService() => _instance;
  RelationshipGraphService._internal();

  List<RelationshipNode> _nodes = [];
  List<RelationshipEdge> _edges = [];

  List<RelationshipNode> get nodes => List.unmodifiable(_nodes);
  List<RelationshipEdge> get edges => List.unmodifiable(_edges);

  /// Initializes graph nodes and relationships matching the design mockup (media_1795108410560_43b2d695.jpg)
  void initializeWithDefaults() {
    _nodes = [
      const RelationshipNode(
        id: 'node_ayesha',
        name: 'Ayesha',
        roleOrRelation: 'Daughter',
        type: RelationshipNodeType.person,
        memoryCount: 14,
        linkedCount: 3,
        relativePosition: Offset(-0.62, -0.60),
        linkedMemoryIds: ['mem_1', 'mem_school', 'mem_3'],
      ),
      const RelationshipNode(
        id: 'node_nani',
        name: 'Nani',
        roleOrRelation: 'Grandmother',
        type: RelationshipNodeType.person,
        memoryCount: 9,
        linkedCount: 2,
        relativePosition: Offset(0.62, -0.60),
        linkedMemoryIds: ['mem_1'],
      ),
      const RelationshipNode(
        id: 'node_lahore',
        name: 'Lahore',
        roleOrRelation: 'Born in',
        type: RelationshipNodeType.place,
        memoryCount: 8,
        linkedCount: 4,
        relativePosition: Offset(-0.74, 0.18),
        linkedMemoryIds: ['mem_1', 'mem_2', 'mem_6'],
      ),
      const RelationshipNode(
        id: 'node_eid',
        name: "Eid '98",
        roleOrRelation: 'Celebrated',
        type: RelationshipNodeType.event,
        memoryCount: 4,
        linkedCount: 4,
        relativePosition: Offset(0.74, 0.15),
        linkedMemoryIds: ['mem_1'],
      ),
      const RelationshipNode(
        id: 'node_wedding',
        name: 'Wedding',
        roleOrRelation: 'Married',
        type: RelationshipNodeType.event,
        memoryCount: 5,
        linkedCount: 2,
        relativePosition: Offset(-0.38, 0.72),
        linkedMemoryIds: ['mem_5'],
      ),
      const RelationshipNode(
        id: 'node_karachi',
        name: 'Karachi',
        roleOrRelation: 'Lives in',
        type: RelationshipNodeType.place,
        memoryCount: 6,
        linkedCount: 2,
        relativePosition: Offset(0.38, 0.72),
        linkedMemoryIds: ['mem_school'],
      ),
    ];

    _edges = [
      // Primary radial connections from center patient
      const RelationshipEdge(
        id: 'edge_ayesha',
        sourceNodeId: 'center',
        targetNodeId: 'node_ayesha',
        label: 'daughter',
      ),
      const RelationshipEdge(
        id: 'edge_nani',
        sourceNodeId: 'center',
        targetNodeId: 'node_nani',
        label: 'grandmother',
      ),
      const RelationshipEdge(
        id: 'edge_lahore',
        sourceNodeId: 'center',
        targetNodeId: 'node_lahore',
        label: 'born in',
      ),
      const RelationshipEdge(
        id: 'edge_eid',
        sourceNodeId: 'center',
        targetNodeId: 'node_eid',
        label: 'celebrated',
      ),
      const RelationshipEdge(
        id: 'edge_wedding',
        sourceNodeId: 'center',
        targetNodeId: 'node_wedding',
        label: 'married',
      ),
      const RelationshipEdge(
        id: 'edge_karachi',
        sourceNodeId: 'center',
        targetNodeId: 'node_karachi',
        label: 'lives in',
      ),

      // Secondary cross-entity dashed associations
      const RelationshipEdge(
        id: 'dash_ayesha_lahore',
        sourceNodeId: 'node_ayesha',
        targetNodeId: 'node_lahore',
        label: '',
        isDashed: true,
      ),
      const RelationshipEdge(
        id: 'dash_nani_eid',
        sourceNodeId: 'node_nani',
        targetNodeId: 'node_eid',
        label: '',
        isDashed: true,
      ),
      const RelationshipEdge(
        id: 'dash_wedding_karachi',
        sourceNodeId: 'node_wedding',
        targetNodeId: 'node_karachi',
        label: '',
        isDashed: true,
      ),
    ];
  }

  /// Builds the graph from all of the patient's saved memories (FE-3).
  ///
  /// Every unique person, place, and memory event becomes a node positioned
  /// radially around the patient center without overlapping. Nodes that appear
  /// together in the same memory are linked with dashed edges, and counts
  /// reflect the exact number of memories and connected places/people.
  void initializeFromMemories(List<MemoryModel> memories) {
    if (memories.isEmpty) {
      _nodes = [];
      _edges = [];
      return;
    }

    final order = <String>[];
    final names = <String, String>{};
    final types = <String, RelationshipNodeType>{};
    final memoryIds = <String, List<String>>{};
    final linkedPlacesByKey = <String, Set<String>>{};
    final linkedPeopleByKey = <String, Set<String>>{};
    final linked = <String>{};
    final linkPairs = <List<String>>[];

    String register(
      String name,
      RelationshipNodeType type,
      MemoryModel memory,
    ) {
      final trimmed = name.trim();
      final key = '${type.name}:${trimmed.toLowerCase()}';
      if (!names.containsKey(key)) {
        names[key] = trimmed;
        types[key] = type;
        memoryIds[key] = <String>[];
        linkedPlacesByKey[key] = <String>{};
        linkedPeopleByKey[key] = <String>{};
        order.add(key);
      }
      if (!memoryIds[key]!.contains(memory.id)) {
        memoryIds[key]!.add(memory.id);
      }
      if (memory.place.trim().isNotEmpty) {
        linkedPlacesByKey[key]!.add(memory.place.trim().toLowerCase());
      }
      for (final p in memory.taggedPeople) {
        if (p.trim().isNotEmpty) {
          linkedPeopleByKey[key]!.add(p.trim().toLowerCase());
        }
      }
      return key;
    }

    void link(String a, String b) {
      final pair = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
      if (a == b || !linked.add(pair)) return;
      linkPairs.add([a, b]);
    }

    for (final memory in memories) {
      final title = memory.title.trim().isEmpty
          ? 'Untitled memory'
          : memory.title.trim();
      final eventKey = register(title, RelationshipNodeType.event, memory);
      if (memory.place.trim().isNotEmpty) {
        final placeKey = register(memory.place, RelationshipNodeType.place, memory);
        link(eventKey, placeKey);
      }
      for (final person in memory.taggedPeople) {
        if (person.trim().isEmpty) continue;
        final personKey = register(person, RelationshipNodeType.person, memory);
        link(eventKey, personKey);
      }
    }

    final eventKeys = order
        .where((k) => types[k] == RelationshipNodeType.event)
        .toList();
    final eventIndexByKey = <String, int>{
      for (var i = 0; i < eventKeys.length; i++) eventKeys[i]: i,
    };

    // Map each non-event node to the event indices it belongs to.
    final connectedEventsByKey = <String, List<int>>{};
    for (final pair in linkPairs) {
      final a = pair[0];
      final b = pair[1];
      if (types[a] == RelationshipNodeType.event &&
          types[b] != RelationshipNodeType.event) {
        connectedEventsByKey.putIfAbsent(b, () => []).add(eventIndexByKey[a]!);
      } else if (types[b] == RelationshipNodeType.event &&
          types[a] != RelationshipNodeType.event) {
        connectedEventsByKey.putIfAbsent(a, () => []).add(eventIndexByKey[b]!);
      }
    }

    final positionsByKey = _computeClusteredPositions(
      order: order,
      types: types,
      eventKeys: eventKeys,
      connectedEventsByKey: connectedEventsByKey,
    );

    final idByKey = <String, String>{};
    final nodes = <RelationshipNode>[];
    for (final key in order) {
      final type = types[key]!;
      final ids = memoryIds[key]!;
      final id = 'saved_${nodes.length}';
      idByKey[key] = id;

      final linkedCount = switch (type) {
        RelationshipNodeType.person => linkedPlacesByKey[key]!.length,
        RelationshipNodeType.place => linkedPeopleByKey[key]!.length,
        RelationshipNodeType.event => linkedPeopleByKey[key]!.length,
      };

      nodes.add(
        RelationshipNode(
          id: id,
          name: names[key]!,
          roleOrRelation: switch (type) {
            RelationshipNodeType.person => 'Person',
            RelationshipNodeType.place => 'Place',
            RelationshipNodeType.event => 'Memory',
          },
          type: type,
          memoryCount: ids.length,
          linkedCount: linkedCount,
          relativePosition: positionsByKey[key] ?? Offset.zero,
          linkedMemoryIds: ids,
        ),
      );
    }

    _nodes = nodes;
    _edges = [
      // Primary solid links: Patient center -> each Memory Event
      for (final node in nodes)
        if (node.type == RelationshipNodeType.event)
          RelationshipEdge(
            id: 'saved_edge_${node.id}',
            sourceNodeId: 'center',
            targetNodeId: node.id,
            label: 'memory',
          ),
      // Entity links: Memory Event -> its Place & People (no center spiderweb)
      for (final pair in linkPairs)
        RelationshipEdge(
          id: 'link_${idByKey[pair[0]]}_${idByKey[pair[1]]}',
          sourceNodeId: idByKey[pair[0]]!,
          targetNodeId: idByKey[pair[1]]!,
          label: types[pair[0]] == RelationshipNodeType.place ||
                  types[pair[1]] == RelationshipNodeType.place
              ? 'at'
              : 'with',
          isDashed: true,
        ),
    ];
  }

  /// Clusters each Event with its connected Place and People into weighted
  /// angular sectors around the center so crowded memories get proportionally
  /// more room and labels never collide.
  Map<String, Offset> _computeClusteredPositions({
    required List<String> order,
    required Map<String, RelationshipNodeType> types,
    required List<String> eventKeys,
    required Map<String, List<int>> connectedEventsByKey,
  }) {
    final pos = <String, Offset>{};
    final eventCount = eventKeys.length;
    if (eventCount == 0) return pos;

    final nonEventKeys = order
        .where((k) => types[k] != RelationshipNodeType.event)
        .toList();

    final sectorNodes = <int, List<String>>{};
    final sharedNodes = <String>[];
    for (final key in nonEventKeys) {
      final evs = (connectedEventsByKey[key] ?? const [0]).toSet().toList();
      if (evs.length == 1) {
        sectorNodes.putIfAbsent(evs.first, () => []).add(key);
      } else {
        sharedNodes.add(key);
      }
    }

    final eventAngles = <int, double>{};
    final sectorSpans = <int, double>{};

    if (eventCount == 1) {
      eventAngles[0] = -pi / 2;
      sectorSpans[0] = 2 * pi;
      pos[eventKeys[0]] = const Offset(0, -0.48);

      final n = nonEventKeys.length;
      for (var i = 0; i < n; i++) {
        final angle = n == 1
            ? pi / 2
            : (pi * 0.08) + (pi * 0.84 * (i / (n - 1)));
        final r = n >= 5 && i.isOdd ? 1.04 : 0.90;
        pos[nonEventKeys[i]] = Offset(r * cos(angle), r * sin(angle));
      }
    } else {
      // Allocate each Event an angular sector proportional to its child count
      // so a memory with 7 people gets ~4x the space of a memory with 1 place.
      final weights = <int>[
        for (var i = 0; i < eventCount; i++)
          max(2, 1 + (sectorNodes[i]?.length ?? 0)),
      ];
      final totalWeight = weights.fold<int>(0, (a, b) => a + b);

      // Start at -pi/2 so the first sector is centered cleanly.
      var cursor = -pi / 2 - (pi * weights[0] / totalWeight);
      final eventRadius = eventCount <= 4 ? 0.50 : 0.48;
      for (var i = 0; i < eventCount; i++) {
        final span = (2 * pi) * (weights[i] / totalWeight);
        final midAngle = cursor + span / 2;
        sectorSpans[i] = span;
        eventAngles[i] = midAngle;
        pos[eventKeys[i]] = Offset(
          eventRadius * cos(midAngle),
          eventRadius * sin(midAngle),
        );
        cursor += span;
      }

      for (final entry in sectorNodes.entries) {
        final baseAngle = eventAngles[entry.key]!;
        final span = sectorSpans[entry.key]!;
        final items = entry.value;
        items.sort((a, b) => types[a]!.index.compareTo(types[b]!.index));
        final m = items.length;
        for (var i = 0; i < m; i++) {
          final frac = m == 1 ? 0.0 : ((i / (m - 1)) - 0.5);
          final usable = min(span * 0.90, max(1.0, m * 0.56));
          final angle = baseAngle + frac * usable;
          final radius = m >= 5 && i.isOdd ? 1.06 : 0.92;
          pos[items[i]] = Offset(radius * cos(angle), radius * sin(angle));
        }
      }

      for (final key in sharedNodes) {
        final evs = connectedEventsByKey[key]!;
        var sx = 0.0;
        var sy = 0.0;
        for (final idx in evs) {
          final a = eventAngles[idx]!;
          sx += cos(a);
          sy += sin(a);
        }
        final meanAngle = (sx.abs() < 1e-4 && sy.abs() < 1e-4)
            ? 0.0
            : atan2(sy, sx);
        const radius = 0.90;
        pos[key] = Offset(radius * cos(meanAngle), radius * sin(meanAngle));
      }
    }

    // Elliptical repulsion pass (wider vertical clearance for bottom label
    // pills) so circles and name pills never overlap each other or the center.
    final keys = pos.keys.toList();
    const minRx = 0.44;
    const minRy = 0.48;
    for (var step = 0; step < 45; step++) {
      for (var i = 0; i < keys.length; i++) {
        for (var j = i + 1; j < keys.length; j++) {
          final k1 = keys[i];
          final k2 = keys[j];
          final p1 = pos[k1]!;
          final p2 = pos[k2]!;
          final dx = p2.dx - p1.dx;
          final dy = p2.dy - p1.dy;
          final scaledDist = sqrt(
            (dx / minRx) * (dx / minRx) + (dy / minRy) * (dy / minRy),
          );
          if (scaledDist < 1.0) {
            final dir = scaledDist > 1e-4
                ? Offset(dx / minRx, dy / minRy) / scaledDist
                : Offset(cos(i + 0.7), sin(j + 0.7));
            final push = (1.0 - scaledDist) * 0.45;
            final delta = Offset(dir.dx * minRx * push, dir.dy * minRy * push);
            if (types[k1] != RelationshipNodeType.event) {
              pos[k1] = _clampRadius(p1 - delta, 0.50, 1.08);
            }
            if (types[k2] != RelationshipNodeType.event) {
              pos[k2] = _clampRadius(p2 + delta, 0.50, 1.08);
            }
          }
        }
      }
    }

    return pos;
  }

  Offset _clampRadius(Offset p, double minR, double maxR) {
    final d = p.distance;
    if (d < 1e-4) return Offset(minR, 0);
    if (d < minR) return p * (minR / d);
    if (d > maxR) return p * (maxR / d);
    return p;
  }

  /// Adds a new entity node and connects it to the graph
  RelationshipNode addNode({
    required String name,
    required String relation,
    required RelationshipNodeType type,
    List<String> linkedMemoryIds = const [],
  }) {
    final angle = -pi / 2 + (_nodes.length * 2.39996); // golden-angle spacing
    const radius = 0.82;
    final pos = Offset(radius * cos(angle), radius * sin(angle));

    final newNode = RelationshipNode(
      id: 'node_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      roleOrRelation: relation,
      type: type,
      memoryCount: linkedMemoryIds.isNotEmpty ? linkedMemoryIds.length : 1,
      linkedCount: 1,
      relativePosition: pos,
      linkedMemoryIds: linkedMemoryIds,
    );

    _nodes.add(newNode);

    _edges.add(
      RelationshipEdge(
        id: 'edge_${newNode.id}',
        sourceNodeId: 'center',
        targetNodeId: newNode.id,
        label: relation.toLowerCase(),
      ),
    );

    return newNode;
  }

  /// Finds memories associated with a given relationship node
  List<MemoryModel> getMemoriesForNode(
    RelationshipNode node,
    List<MemoryModel> allMemories,
  ) {
    return allMemories.where((m) {
      if (node.linkedMemoryIds.contains(m.id)) return true;

      final nodeNameLower = node.name.trim().toLowerCase();
      if (node.type == RelationshipNodeType.person) {
        return m.taggedPeople.any(
          (p) => p.trim().toLowerCase() == nodeNameLower,
        );
      } else if (node.type == RelationshipNodeType.place) {
        return m.place.trim().toLowerCase() == nodeNameLower;
      } else {
        return m.title.trim().toLowerCase() == nodeNameLower;
      }
    }).toList();
  }
}
